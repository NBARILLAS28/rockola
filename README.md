# ROCKOLA (MYUSIC)

PWA de música con licencia abierta (Jamendo). Una canción a la vez, con tu círculo.

- `public/` es lo que se publica (Cloudflare Workers, assets estáticos).
- `supabase/` NO se publica: schema.sql y guía para el Círculo.
- Sin build: en Cloudflare deja el *Build command* vacío y el *Deploy command* `npx wrangler deploy`.
