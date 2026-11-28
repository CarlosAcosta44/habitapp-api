import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  buildGmailSmtpContext,
  GmailSmtpContext,
  trySendViaGmailSmtp,
} from '../../../core/mail/smtp-transport.helper';

@Injectable()
export class EmailService {
  private readonly logger = new Logger(EmailService.name);
  private readonly apiKey: string;
  private readonly fromEmail: string;
  private readonly smtpCtx: GmailSmtpContext;

  constructor(private readonly configService: ConfigService) {
    this.smtpCtx = buildGmailSmtpContext(this.configService);
    this.apiKey = this.configService.get<string>('RESEND_API_KEY') || '';
    this.fromEmail =
      this.configService.get<string>('EMAIL_FROM') ||
      `HabitApp <${this.smtpCtx.gmailUser}>`;
  }

  async sendEmail(to: string, subject: string, html: string): Promise<boolean> {
    const sentBySmtp = await trySendViaGmailSmtp(
      this.smtpCtx,
      to,
      subject,
      html,
      (msg) => this.logger.log(msg),
      (err) => this.logger.error(err),
    );
    if (sentBySmtp) return true;

    if (!this.apiKey) {
      this.logger.warn(
        'GMAIL_APP_PASSWORD / RESEND_API_KEY no configuradas. Saltando envío de correo.',
      );
      return false;
    }

    try {
      const response = await fetch('https://api.resend.com/emails', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${this.apiKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          from: this.fromEmail,
          to: [to],
          subject,
          html,
        }),
      });

      const data = await response.json();

      if (!response.ok) {
        this.logger.error(
          `Error al enviar correo vía Resend: ${JSON.stringify(data)}`,
        );
        return false;
      }

      this.logger.log(`Correo enviado exitosamente a ${to}. ID: ${data.id}`);
      return true;
    } catch (error) {
      const err = error as Error;
      this.logger.error(`Excepción al enviar correo a ${to}: ${err.message}`);
      return false;
    }
  }
}
