# Círculo de amigos de ROCKOLA — puesta en marcha (10 minutos)

El Círculo guarda cuentas, amigos y canciones compartidas en Supabase.
Sin esto, ROCKOLA funciona igual; solo el Círculo pide conectarse.

## Pasos
1. Crea un proyecto **nuevo** en supabase.com (gratis). No lo mezcles con proyectos de la empresa.
2. Abre **SQL Editor**, pega todo `schema.sql` y pulsa **Run**. Se puede ejecutar más de una vez.
3. En **Authentication → Providers → Email**:
   - Para probar rápido, desactiva **Confirm email**.
   - Si lo dejas activo, cada persona debe confirmar su correo antes de entrar (la app ya avisa).
4. En **Project Settings → API**, copia la **Project URL** y la clave **publishable** (o **anon**).
5. En ROCKOLA ve a **Ajustes → Círculo de amigos** y pégalas.
   Para dejarlas fijas, ponlas en `const SB={url:'',key:''}` al inicio del script de `index.html` antes de publicar.

Nunca pegues la clave `service_role` en la app.

## Qué protege la base de datos
- Solo ves las canciones y el perfil de tus amigos y los tuyos.
- Las amistades solo se crean con un código de invitación (y son mutuas).
- Cada persona puede compartir máximo **2 canciones por semana** (semana = lunes 00:00, hora de Guatemala). Lo aplica el servidor, no solo la app.
- Si un código se filtra, la persona toca **Nuevo código** y el anterior deja de servir.
- Notas de máximo 140 caracteres.
