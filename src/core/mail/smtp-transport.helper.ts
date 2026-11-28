import { ConfigService } from '@nestjs/config';
import * as nodemailer from 'nodemailer';
import type { Transporter } from 'nodemailer';

export interface GmailSmtpContext {
  readonly gmailUser: string;
  readonly smtpTransporter: Transporter | null;
}

export function buildGmailSmtpContext(
  configService: ConfigService,
): GmailSmtpContext {
  const gmailUser =
    configService.get<string>('GMAIL_USER') || 'habitapp296@gmail.com';
  const gmailAppPassword = (configService.get<string>('GMAIL_APP_PASSWORD') || '')
    .replaceAll(/\s+/g, '')
    .trim();

  if (!gmailUser || !gmailAppPassword) {
    return { gmailUser, smtpTransporter: null };
  }

  const smtpTransporter = nodemailer.createTransport({
    host: 'smtp.gmail.com',
    port: 465,
    secure: true,
    auth: {
      user: gmailUser,
      pass: gmailAppPassword,
    },
  });

  return { gmailUser, smtpTransporter };
}

export async function trySendViaGmailSmtp(
  ctx: GmailSmtpContext,
  to: string,
  subject: string,
  html: string,
  onSuccess?: (msg: string) => void,
  onError?: (msg: string) => void,
): Promise<boolean> {
  if (!ctx.smtpTransporter) return false;
  try {
    await ctx.smtpTransporter.sendMail({
      from: `"HabitApp" <${ctx.gmailUser}>`,
      to,
      subject,
      html,
    });
    onSuccess?.(`Correo enviado vía Gmail SMTP a ${to}`);
    return true;
  } catch (err) {
    const error = err as Error;
    onError?.(`Error Gmail SMTP (${to}): ${error.message}`);
    return false;
  }
}

