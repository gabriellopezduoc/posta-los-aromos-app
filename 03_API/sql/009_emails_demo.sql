-- 009_emails_demo.sql  (OPCIONAL, no aplicado)
-- RF-12: los usuarios demo del seed tienen teléfono pero NO correo, así que
-- OTP_CANAL=EMAIL o AMBOS no tiene destinatario real.
-- Este script asigna correos de ejemplo SOLO si el usuario aún no tiene uno.
--
-- IMPORTANTE: reemplazar los correos por direcciones reales antes de usar un
-- gateway de correo (SendGrid, Resend, SMTP). Los dominios de ejemplo no
-- entregan mensajes. Revisar y aplicar manualmente desde el Dashboard.

UPDATE public.usuarios
   SET email = 'admin.demo@example.com'
 WHERE rut = '12345678-5' AND email IS NULL;

UPDATE public.usuarios
   SET email = 'paciente.demo@example.com'
 WHERE rut = '11111111-1' AND email IS NULL;

UPDATE public.usuarios
   SET email = 'medico.demo@example.com'
 WHERE rut = '22222222-2' AND email IS NULL;

UPDATE public.usuarios
   SET email = 'familiar.demo@example.com'
 WHERE rut = '33333333-3' AND email IS NULL;

-- Verificación (solo lectura):
-- SELECT rut, email, telefono FROM public.usuarios ORDER BY id_usuario;
