// Edge Function: send-push
// Envia notificações FCM para os aparelhos da família.
// Modos:
//   { type: 'activity', family_id, actor, title, body }  ← triggers do banco
//   { type: 'reminders' }                                ← pg_cron (1/min)
//
// Secrets necessários (Edge Functions → send-push → Secrets):
//   FIREBASE_SERVICE_ACCOUNT  = conteúdo do json da conta de serviço
//   CRON_SECRET               = (o mesmo valor usado em 004_push.sql;
//                                nunca commitar o valor real aqui)
//
// IMPORTANTE: desative "Enforce JWT verification" nesta função
// (as chamadas vêm do banco/cron, protegidas pelo x-cron-secret).

import { createClient } from 'npm:@supabase/supabase-js@2';
import { JWT } from 'npm:google-auth-library@9';

const supabase = createClient(
  Deno.env.get('SUPABASE_URL')!,
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
);

const serviceAccount = JSON.parse(Deno.env.get('FIREBASE_SERVICE_ACCOUNT')!);
const CRON_SECRET = Deno.env.get('CRON_SECRET')!;

async function fcmAccessToken(): Promise<string> {
  const jwt = new JWT({
    email: serviceAccount.client_email,
    key: serviceAccount.private_key,
    scopes: ['https://www.googleapis.com/auth/firebase.messaging'],
  });
  const credentials = await jwt.authorize();
  return credentials.access_token!;
}

async function sendTo(tokens: string[], title: string, body: string) {
  if (tokens.length === 0) return;
  const accessToken = await fcmAccessToken();
  const url =
    `https://fcm.googleapis.com/v1/projects/${serviceAccount.project_id}/messages:send`;

  for (const token of tokens) {
    const res = await fetch(url, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        message: { token, notification: { title, body } },
      }),
    });
    // Token inválido (app desinstalado etc.) → remove do banco.
    if (res.status === 404 || res.status === 400) {
      await supabase.from('device_tokens').delete().eq('token', token);
    }
  }
}

Deno.serve(async (req) => {
  if (req.headers.get('x-cron-secret') !== CRON_SECRET) {
    return new Response('unauthorized', { status: 401 });
  }
  const payload = await req.json();

  // ----- Atividade da família (exceto quem fez a ação) -----
  if (payload.type === 'activity') {
    const { data } = await supabase
      .from('device_tokens')
      .select('token, user_id')
      .eq('family_id', payload.family_id);
    const tokens = (data ?? [])
      .filter((t) => t.user_id !== payload.actor)
      .map((t) => t.token);
    await sendTo(tokens, payload.title ?? '🛒 Lista Fácil', payload.body ?? '');
  }

  // ----- Lembretes vencidos (chamado pelo cron a cada minuto) -----
  if (payload.type === 'reminders') {
    const now = new Date().toISOString();
    const { data: due } = await supabase
      .from('reminders')
      .select('*')
      .eq('enabled', true)
      .is('deleted_at', null) // tombstone: excluído no app não dispara
      .lte('next_date', now);

    for (const r of due ?? []) {
      const { data: deviceRows } = await supabase
        .from('device_tokens')
        .select('token')
        .eq('user_id', r.user_id);
      await sendTo(
        (deviceRows ?? []).map((t) => t.token),
        '🛒 Lembrete de compra',
        r.title,
      );

      // updated_at marca que o SERVIDOR alterou — o app adota via sync
      // (last-write-wins) em vez de reenviar o estado antigo.
      const stamp = new Date().toISOString();
      if (r.repeat_days) {
        // Avança o recorrente para a próxima ocorrência futura.
        let next = new Date(r.next_date);
        const nowDate = new Date();
        while (next <= nowDate) {
          next = new Date(next.getTime() + r.repeat_days * 86400000);
        }
        await supabase
          .from('reminders')
          .update({ next_date: next.toISOString(), updated_at: stamp })
          .eq('id', r.id);
      } else {
        await supabase
          .from('reminders')
          .update({ enabled: false, updated_at: stamp })
          .eq('id', r.id);
      }
    }
  }

  return new Response('ok');
});
