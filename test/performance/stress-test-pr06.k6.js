import http from 'k6/http';
import { check, sleep } from 'k6';

/**
 * Prueba de Estrés (Stress Test) — HabitApp API
 * Evalúa el comportamiento del sistema bajo cargas progresivas superiores a la carga esperada
 * (50 → 150 → 250 usuarios virtuales concurrentes) y verifica su recuperación al bajar la carga.
 */
export const options = {
  stages: [
    { duration: '30s', target: 50 },   // Carga normal
    { duration: '1m', target: 150 },   // Por encima de lo esperado
    { duration: '1m', target: 250 },   // Punto de estrés alto
    { duration: '30s', target: 50 },   // Recuperación
    { duration: '20s', target: 0 },    // Enfriamiento
  ],
  thresholds: {
    http_req_duration: ['p(95)<2000'],
    http_req_failed: ['rate<0.05'],
  },
};

const BASE_URL = __ENV.BASE_URL || 'http://localhost:4000/api/v1';

export default function () {
  const healthRes = http.get(`${BASE_URL}/health`);
  check(healthRes, {
    'health responde 200 bajo estrés': (r) => r.status === 200,
  });

  if (__ENV.TEST_EMAIL && __ENV.TEST_PASSWORD) {
    const loginRes = http.post(
      `${BASE_URL}/auth/login`,
      JSON.stringify({ email: __ENV.TEST_EMAIL, password: __ENV.TEST_PASSWORD }),
      { headers: { 'Content-Type': 'application/json' } },
    );
    check(loginRes, {
      'login controlado (sin 5xx)': (r) => r.status < 500,
    });
  }

  sleep(0.5);
}
