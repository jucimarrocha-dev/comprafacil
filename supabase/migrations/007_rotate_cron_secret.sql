-- Migração 007: rotaciona o CRON_SECRET
--
-- POR QUE: o segredo antigo (lf_push_...) foi commitado em texto puro e
-- continua acessível no histórico do git. Quem o tiver consegue disparar
-- push para os aparelhos da família. Tirar dos arquivos não basta —
-- é preciso trocar o valor.
--
-- ONDE ELE MORA: em dois lugares que precisam bater.
--   1. Edge Function `send-push` → Secrets → CRON_SECRET  (quem valida)
--   2. Aqui dentro, nas funções de trigger e no job do cron (quem envia)
--
-- ORDEM: faça os dois seguidos. Entre um e outro o push para de
-- funcionar (o header não confere) — falha fechada, não abre brecha.
--
-- ANTES DE EXECUTAR: troque as 3 ocorrências de COLE_AQUI_O_CRON_SECRET
-- pelo valor novo, o MESMO que você colocou no Secrets da Edge Function.

-- ---------- 1. Novo item na lista → push ----------

create or replace function public.notify_item_added()
returns trigger
language plpgsql
security definer
as $$
begin
  perform net.http_post(
    url := 'https://ycvrrroavefazgyuuwua.supabase.co/functions/v1/send-push',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', 'COLE_AQUI_O_CRON_SECRET'
    ),
    body := jsonb_build_object(
      'type', 'activity',
      'family_id', new.family_id,
      'actor', auth.uid(),
      'title', '🛒 Lista Fácil',
      'body', 'Novo item adicionado à lista da família'
    )
  );
  return new;
end;
$$;

-- ---------- 2. Compra concluída → push ----------

create or replace function public.notify_list_completed()
returns trigger
language plpgsql
security definer
as $$
begin
  if new.status = 2 and (old.status is distinct from 2) then
    perform net.http_post(
      url := 'https://ycvrrroavefazgyuuwua.supabase.co/functions/v1/send-push',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'x-cron-secret', 'COLE_AQUI_O_CRON_SECRET'
      ),
      body := jsonb_build_object(
        'type', 'activity',
        'family_id', new.family_id,
        'actor', auth.uid(),
        'title', '🛒 Lista Fácil',
        'body', 'Compra "' || new.name || '" concluída! 🎉'
      )
    );
  end if;
  return new;
end;
$$;

-- ---------- 3. Lembretes vencidos (cron, 1x/min) ----------
-- Remove o job antigo antes de recriar: dependendo da versão do pg_cron,
-- reagendar pelo mesmo nome duplica em vez de substituir.

select cron.unschedule('send-reminders')
where exists (select 1 from cron.job where jobname = 'send-reminders');

select cron.schedule(
  'send-reminders',
  '* * * * *',
  $$
  select net.http_post(
    url := 'https://ycvrrroavefazgyuuwua.supabase.co/functions/v1/send-push',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', 'COLE_AQUI_O_CRON_SECRET'
    ),
    body := jsonb_build_object('type', 'reminders')
  );
  $$
);

-- ---------- Conferência ----------
-- Deve devolver 1 linha, com o job apontando para send-push:
--   select jobname, schedule, active from cron.job
--   where jobname = 'send-reminders';
--
-- Teste de ponta a ponta: adicione um item numa lista da família pelo
-- outro aparelho. Se o push chegar, os dois lados estão com o mesmo
-- segredo. Se não chegar, algum dos dois ficou com o valor antigo.
