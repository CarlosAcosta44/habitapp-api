import {
  Injectable,
  InternalServerErrorException,
} from '@nestjs/common';
import { SupabaseService } from '../../../core/supabase/services/supabase.service';

interface RawHabito {
  idhabito: string;
  nombre: string;
  descripcion: string | null;
  fechainicio: string;
  fechafin: string | null;
  estado: string;
  puntos: number;
  meta_diaria: number;
  unidad_medida: string;
  idusuario: string;
  idcategoria: string;
  dias_semana?: number[];
  categorias_habitos?: {
    idcategoria: string;
    nombre: string;
    descripcion: string | null;
    icono: string | null;
  } | null;
  recordatorios?: Array<{
    idrecordatorio: string;
    hora: string;
    mensaje: string;
    activo: boolean;
  }>;
}

@Injectable()
export class HabitsRepository {
  constructor(private readonly supabaseService: SupabaseService) {}

  private getLocalHoy(tzOffset?: number): string {
    const d = new Date();
    if (typeof tzOffset === "number" && !Number.isNaN(tzOffset) && tzOffset !== 0) {
      const localTime = new Date(d.getTime() - tzOffset * 60000);
      return localTime.toISOString().split("T")[0];
    }
    const year = d.getFullYear();
    const month = String(d.getMonth() + 1).padStart(2, "0");
    const day = String(d.getDate()).padStart(2, "0");
    return `${year}-${month}-${day}`;
  }

  private get db() {
    return this.supabaseService.getClient().schema('seguimiento');
  }

  private readonly SELECT_WITH_CATEGORIA = `
    idhabito, nombre, descripcion, fechainicio, fechafin, estado,
    puntos, meta_diaria, unidad_medida, idusuario, idcategoria, dias_semana,
    categorias_habitos!fk_habitos_categoria(idcategoria, nombre, descripcion, icono),
    recordatorios(idrecordatorio, hora, mensaje, activo)
  `;

  mapToDomain(row: RawHabito) {
    return {
      idHabito: row.idhabito,
      nombre: row.nombre,
      descripcion: row.descripcion,
      fechaInicio: row.fechainicio,
      fechaFin: row.fechafin,
      estado: row.estado,
      puntos: row.puntos,
      metaDiaria: row.meta_diaria,
      unidadMedida: row.unidad_medida,
      idUsuario: row.idusuario,
      idCategoria: row.idcategoria,
      diasSemana: row.dias_semana ?? [1, 2, 3, 4, 5, 6, 7],
      recordatorios: (row.recordatorios || []).map((r: any) => ({
        idRecordatorio: r.idrecordatorio,
        hora: typeof r.hora === 'string' ? r.hora.slice(0, 5) : r.hora,
        mensaje: r.mensaje,
        activo: r.activo,
      })),
      categoria: row.categorias_habitos
        ? {
            idCategoria: row.categorias_habitos.idcategoria,
            nombre: row.categorias_habitos.nombre,
            descripcion: row.categorias_habitos.descripcion,
            icono: row.categorias_habitos.icono,
          }
        : null,
    };
  }

  async findById(idHabito: string) {
    const { data, error } = await this.db
      .from('habitos')
      .select(this.SELECT_WITH_CATEGORIA)
      .eq('idhabito', idHabito)
      .returns<RawHabito>()
      .single<RawHabito>();

    if (error && error.code !== 'PGRST116') {
      throw new InternalServerErrorException(
        `Error al buscar hábito: ${error.message}`,
      );
    }
    return data ? this.mapToDomain(data) : null;
  }

  async findByUserId(userId: string, estado?: string) {
    let query = this.db
      .from('habitos')
      .select(this.SELECT_WITH_CATEGORIA)
      .eq('idusuario', userId)
      .order('fechainicio', { ascending: false })
      .returns<RawHabito[]>();

    if (estado) query = (query as any).eq('estado', estado);

    const { data, error } = await query;
    if (error) {
      throw new InternalServerErrorException(
        `Error al obtener hábitos: ${error.message}`,
      );
    }
    return (data ?? []).map((row: RawHabito) => this.mapToDomain(row));
  }

  private calculateStreakMetrics(
    fechasCompletadas: string[],
    hoy: string,
    diasSemana?: number[] | null,
  ): { rachaActual: number; mejorRacha: number } {
    const validDates = fechasCompletadas.filter(
      (f): f is string => typeof f === 'string' && f.length >= 10 && f <= hoy,
    );
    if (validDates.length === 0) {
      return { rachaActual: 0, mejorRacha: 0 };
    }

    const scheduledDays =
      Array.isArray(diasSemana) && diasSemana.length > 0
        ? diasSemana
        : [1, 2, 3, 4, 5, 6, 7];

    const esDiaProgramado = (fechaStr: string): boolean => {
      const [y, m, d] = fechaStr.split('-').map(Number);
      const jsDay = new Date(Date.UTC(y, m - 1, d)).getUTCDay();
      const isoDay = jsDay === 0 ? 7 : jsDay;
      return scheduledDays.includes(isoDay);
    };

    const getDiaProgramadoAnterior = (fechaStr: string): string => {
      const [y, m, d] = fechaStr.split('-').map(Number);
      let cur = new Date(Date.UTC(y, m - 1, d) - 86400000);
      for (let i = 0; i < 7; i++) {
        const iso = cur.toISOString().split('T')[0];
        if (esDiaProgramado(iso)) return iso;
        cur = new Date(cur.getTime() - 86400000);
      }
      return cur.toISOString().split('T')[0];
    };

    const fechasSet = new Set(validDates);
    const sortedDesc = [...fechasSet].sort((a, b) => b.localeCompare(a));
    const registroMasReciente = sortedDesc[0];

    const hoyEsProgramado = esDiaProgramado(hoy);
    const ultimoProgramadoRequerido = hoyEsProgramado
      ? hoy
      : getDiaProgramadoAnterior(hoy);
    const penultimoProgramadoRequerido = getDiaProgramadoAnterior(
      ultimoProgramadoRequerido,
    );

    const estaRachaViva =
      registroMasReciente === ultimoProgramadoRequerido ||
      (hoyEsProgramado && registroMasReciente === penultimoProgramadoRequerido);

    let rachaActual = 0;
    if (estaRachaViva) {
      let fechaEval = registroMasReciente;
      while (fechasSet.has(fechaEval)) {
        rachaActual++;
        fechaEval = getDiaProgramadoAnterior(fechaEval);
      }
    }

    let mejorRacha = 0;
    for (const fecha of fechasSet) {
      let racha = 1;
      let prev = getDiaProgramadoAnterior(fecha);
      while (fechasSet.has(prev)) {
        racha++;
        prev = getDiaProgramadoAnterior(prev);
      }
      if (racha > mejorRacha) mejorRacha = racha;
    }

    return { rachaActual, mejorRacha };
  }

  async findByUserIdWithRecordToday(userId: string, tzOffset: number = 0) {
    // Calculamos el 'hoy' respetando la zona horaria del usuario
    const hoy = this.getLocalHoy(tzOffset);

    const { data, error } = await this.db
      .from('habitos')
      .select(
        `
        idhabito, nombre, descripcion, fechainicio, fechafin, estado,
        puntos, meta_diaria, unidad_medida, idusuario, idcategoria, dias_semana,
        categorias_habitos!fk_habitos_categoria(idcategoria, nombre, descripcion, icono),
        registro_habitos(idregistro, completado, progreso_actual, puntos_ganados, observacion, fecha),
        recordatorios(idrecordatorio, hora, mensaje, activo)
      `,
      )
      .eq('idusuario', userId)
      .eq('estado', 'Activo')
      .order('nombre', { ascending: true })
      .returns<any[]>();

    if (error) {
      throw new InternalServerErrorException(
        `Error al obtener dashboard: ${error.message}`,
      );
    }

    return (data ?? []).map((row: any) => {
      const registros = row.registro_habitos ?? [];
      const registroHoy = registros.find((r: any) => r.fecha === hoy) ?? null;
      const fechasCompletadas = registros
        .filter((r: any) => r.completado)
        .map((r: any) => r.fecha);

      // Calcular racha actual validando continuidad de días programados hasta hoy/ayer
      const { rachaActual } = this.calculateStreakMetrics(
        fechasCompletadas,
        hoy,
        row.dias_semana,
      );

      return {
        ...this.mapToDomain(row),
        registroHoy: registroHoy
          ? {
              idRegistro: registroHoy.idregistro,
              completado: registroHoy.completado,
              progresoActual: registroHoy.progreso_actual,
              puntosGanados: registroHoy.puntos_ganados,
              observacion: registroHoy.observacion,
            }
          : null,
        fechasCompletadas,
        rachaActual,
      };
    });
  }

  async findCategorias() {
    const { data, error } = await this.supabaseService
      .getClient()
      .schema('seguimiento')
      .from('categorias_habitos')
      .select('idcategoria, nombre, descripcion, icono')
      .order('nombre', { ascending: true })
      .returns<
        { idcategoria: string; nombre: string; descripcion: string | null; icono: string | null }[]
      >();

    if (error) {
      throw new InternalServerErrorException(
        `Error al obtener categorías: ${error.message}`,
      );
    }
    return (data ?? []).map((row) => ({
      idCategoria: row.idcategoria,
      nombre: row.nombre,
      descripcion: row.descripcion,
      icono: row.icono,
    }));
  }

  async create(payload: {
    nombre: string;
    descripcion?: string;
    fechainicio: string;
    fechafin?: string;
    estado: string;
    puntos: number;
    meta_diaria: number;
    unidad_medida: string;
    idusuario: string;
    idcategoria: string;
    dias_semana: number[];
  }) {
    const { data, error } = await this.db
      .from('habitos')
      .insert(payload)
      .select(this.SELECT_WITH_CATEGORIA)
      .returns<RawHabito>()
      .single<RawHabito>();

    if (error) {
      throw new InternalServerErrorException(
        `Error al crear hábito: ${error.message}`,
      );
    }
    return this.mapToDomain(data);
  }

  async update(idHabito: string, payload: any) {
    const { data, error } = await this.db
      .from('habitos')
      .update(payload)
      .eq('idhabito', idHabito)
      .select(this.SELECT_WITH_CATEGORIA)
      .returns<RawHabito>()
      .single<RawHabito>();

    if (error) {
      throw new InternalServerErrorException(
        `Error al actualizar hábito: ${error.message}`,
      );
    }
    return this.mapToDomain(data);
  }

  async getHabitStats(idHabito: string) {
    // Buscar todos los registros de este hábito
    const { data: records, error } = await this.db
      .schema('seguimiento').from('registro_habitos')
      .select('*')
      .eq('idhabito', idHabito)
      .order('fecha', { ascending: false });

    if (error) {
      throw new InternalServerErrorException(
        `Error al obtener registros del hábito: ${error.message}`,
      );
    }

    // Calcular estadísticas respetando continuidad real de fechas hasta hoy/ayer
    const completedDates = (records ?? [])
      .filter((r: any) => r.completado)
      .map((r: any) => r.fecha as string);
    const totalCumplido = completedDates.length;
    const hoy = this.getLocalHoy(0);
    const { rachaActual, mejorRacha } = this.calculateStreakMetrics(
      completedDates,
      hoy,
    );

    // Obtener los últimos 7 días (historialReciente)
    // Asumimos que los registros se crean uno por día, tomamos los primeros 7 (que son los más recientes por el order descending)
    const historialReciente = records.slice(0, 7).map(r => ({
      fecha: r.fecha,
      completado: r.completado,
      progresoActual: r.progreso_actual,
      puntosGanados: r.puntos_ganados,
    })).reverse(); // Invertir para que el más reciente quede al final (L, M, M...)

    return {
      rachaActual,
      mejorRacha,
      totalCumplido,
      historialReciente,
    };
  }

  async delete(idHabito: string): Promise<void> {
    // Soft-delete sagrado (Regla de Oro #2):
    // Preservar registro_habitos y marcar el hábito como 'Inactivo' con fechafin = ayer
    // para que NO aparezca hoy ni en fechas futuras, pero se mantenga intacto en el historial de días pasados.
    const d = new Date();
    d.setDate(d.getDate() - 1);
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, '0');
    const day = String(d.getDate()).padStart(2, '0');
    const ayerStr = `${y}-${m}-${day}`;

    // Desactivar recordatorios asociados
    await this.db.from('recordatorios').update({ activo: false }).eq('idhabito', idHabito);

    const { error } = await this.db
      .from('habitos')
      .update({
        estado: 'Inactivo',
        fechafin: ayerStr,
      })
      .eq('idhabito', idHabito);

    if (error) {
      throw new InternalServerErrorException(
        `Error al eliminar hábito: ${error.message}`,
      );
    }
  }

  async syncRecordatorios(idHabito: string, horas: string[]): Promise<void> {
    await this.db.from('recordatorios').delete().eq('idhabito', idHabito);
    if (horas && horas.length > 0) {
      const records = horas
        .filter((h) => Boolean(h && typeof h === 'string' && h.trim()))
        .map((h) => ({
          idhabito: idHabito,
          hora: h.length === 5 ? `${h}:00` : h,
          mensaje: '¡Es hora de cumplir tu hábito!',
          frecuencia: 'Diario',
          activo: true,
        }));
      if (records.length > 0) {
        await this.db.from('recordatorios').insert(records);
      }
    }
  }
}
