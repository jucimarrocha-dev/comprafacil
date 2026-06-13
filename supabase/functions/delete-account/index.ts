// Edge Function: delete-account
// Exclui a conta do usuário e todos os seus dados (exigência da Play Store).
// - Famílias onde é o ÚNICO membro: apagadas (cascade leva listas, itens,
//   estoque, preços, orçamentos).
// - Famílias com outros membros: ele apenas sai; os dados da família ficam.
// - Por fim, exclui o usuário do Auth (cascade: membership, tokens, lembretes).
//
// Mantenha "Enforce JWT verification" ATIVADO nesta função — o app chama
// autenticado e o usuário só consegue excluir a própria conta.

import { createClient } from 'npm:@supabase/supabase-js@2';

const admin = createClient(
  Deno.env.get('SUPABASE_URL')!,
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
);

Deno.serve(async (req) => {
  const jwt = (req.headers.get('Authorization') ?? '').replace('Bearer ', '');
  const { data: { user } } = await admin.auth.getUser(jwt);
  if (!user) return new Response('unauthorized', { status: 401 });

  const uid = user.id;

  // Famílias onde é o único membro → apagar a família inteira.
  const { data: memberships } = await admin
    .from('family_members')
    .select('family_id')
    .eq('user_id', uid);

  for (const m of memberships ?? []) {
    const { count } = await admin
      .from('family_members')
      .select('*', { count: 'exact', head: true })
      .eq('family_id', m.family_id);
    if ((count ?? 0) <= 1) {
      await admin.from('families').delete().eq('id', m.family_id);
    }
  }

  // Exclui o usuário (cascade: family_members, device_tokens, reminders).
  const { error } = await admin.auth.admin.deleteUser(uid);
  if (error) return new Response(error.message, { status: 500 });

  return new Response('ok');
});
