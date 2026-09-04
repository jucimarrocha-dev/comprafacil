// Edge Function: nfce-parse
// Recebe a URL do QR code de uma NFC-e (a mesma string escaneada no app --
// ver lib/features/scanner/data/nfce_qrcode.dart) e devolve mercado, itens
// e totais já estruturados. O parse do HTML acontece SÓ aqui, nunca no
// app: o layout muda por estado (27 portais diferentes), então cada UF
// suportada entra depois de validar contra um cupom real -- por enquanto
// só Paraná (www.fazenda.pr.gov.br), o único já conferido.
//
// Mantenha "Enforce JWT verification" ATIVADO -- só usuário autenticado
// chama, e é sempre a consulta do PRÓPRIO cupom dele (a chave de acesso
// vem de uma foto/QR que ele mesmo escaneou).

import { createClient } from 'npm:@supabase/supabase-js@2';

const admin = createClient(
  Deno.env.get('SUPABASE_URL')!,
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
);

// Um estado por vez -- cada novo domínio entra só depois de validar o
// parser contra um cupom real desse portal (formato varia por UF).
const ALLOWED_HOSTS = new Set(['www.fazenda.pr.gov.br']);

interface NfceItem {
  name: string | null;
  code: string | null;
  quantity: number | null;
  unit: string | null;
  unitPrice: number | null;
  total: number | null;
}

interface ParsedNfce {
  store: { name: string | null; cnpj: string | null; address: string | null };
  items: NfceItem[];
  totals: {
    itemCount: number | null;
    subtotal: number | null;
    discount: number | null;
    total: number | null;
  };
  payment: { method: string; value: number | null }[];
  note: {
    number: string | null;
    series: string | null;
    emittedAt: string | null;
    protocol: string | null;
    accessKey: string | null;
  };
}

function toNumber(brStr: string | null): number | null {
  if (!brStr) return null;
  const n = parseFloat(brStr.trim().replace(/\./g, '').replace(',', '.'));
  return Number.isNaN(n) ? null : n;
}

function textOf(match: RegExpMatchArray | null): string | null {
  return match ? match[1].replace(/\s+/g, ' ').trim() : null;
}

/// Parser por regex, não DOM: o HTML do portal é gerado por um template
/// fixo e bem regular (tags/classes sempre iguais), então uma lib de DOM
/// completa (WASM, cold start maior) não compensa aqui -- validado campo
/// a campo contra um cupom real de 18 itens antes deste código existir.
function parseNfceHtml(html: string): ParsedNfce {
  const storeName = textOf(html.match(/<div id="u20"[^>]*>([^<]*)<\/div>/));
  const cnpj = textOf(html.match(/CNPJ:\s*([\d./-]+)/));
  const addressMatch = html.match(
    /CNPJ:[\s\S]*?<\/div>\s*<div class="text">([\s\S]*?)<\/div>/,
  );
  const address = addressMatch
    ? addressMatch[1]
      .split(/\s*\n\s*/)
      .map((s) => s.trim())
      .filter(Boolean)
      .join(', ')
      .replace(/,\s*,/g, ',')
      .replace(/,\s*$/, '')
    : null;

  const items: NfceItem[] = [];
  const itemBlocks = html.split(/<tr id="Item \+ \d+">/).slice(1);
  for (const block of itemBlocks) {
    const name = textOf(block.match(/<span class="txtTit2">([^<]*)<\/span>/));
    const code = textOf(
      block.match(/<span class="RCod">\(C[oó]digo:\s*([^)]*)\)<\/span>/),
    );
    const qtyStr = textOf(
      block.match(
        /<span class="Rqtd">\s*<strong>Qtde\.:<\/strong>([^<]*)<\/span>/,
      ),
    );
    const unit = textOf(
      block.match(
        /<span class="RUN">\s*<strong>UN:\s*<\/strong>([^<]*)<\/span>/,
      ),
    );
    const unitPriceStr = textOf(
      block.match(
        /<span class="RvlUnit">\s*<strong>Vl\. Unit\.:<\/strong>\s*([^<]*)<\/span>/,
      ),
    );
    const valorMatches = [
      ...block.matchAll(/<span class="valor">([^<]*)<\/span>/g),
    ];
    const totalStr = valorMatches.length
      ? valorMatches[valorMatches.length - 1][1].trim()
      : null;
    items.push({
      name,
      code,
      quantity: toNumber(qtyStr),
      unit,
      unitPrice: toNumber(unitPriceStr),
      total: toNumber(totalStr),
    });
  }

  const itemCount = toNumber(
    textOf(
      html.match(/Qtd\. total de itens:<\/label>\s*<span[^>]*>([^<]*)<\/span>/),
    ),
  );
  const subtotal = toNumber(
    textOf(html.match(/Valor total R\$:<\/label>\s*<span[^>]*>([^<]*)<\/span>/)),
  );
  const discount = toNumber(
    textOf(html.match(/Descontos R\$:<\/label>\s*<span[^>]*>([^<]*)<\/span>/)),
  );
  const total = toNumber(
    textOf(
      html.match(/Valor a pagar R\$:<\/label>\s*<span[^>]*>([^<]*)<\/span>/),
    ),
  );

  const payment: { method: string; value: number | null }[] = [];
  const paymentMatches = [
    ...html.matchAll(
      /<label class="tx">([^<]*)<\/label>\s*<span class="totalNumb">([^<]*)<\/span>/g,
    ),
  ];
  for (const m of paymentMatches) {
    payment.push({ method: m[1].trim(), value: toNumber(m[2]) });
  }

  const number = textOf(
    html.match(/<strong>N[uú]mero:\s*<\/strong>\s*([^\s<]*)/),
  );
  const series = textOf(
    html.match(/<strong>\s*S[eé]rie:\s*<\/strong>\s*([^\s<]*)/),
  );
  const emittedAt = textOf(
    html.match(/<strong>\s*Emiss[aã]o:\s*<\/strong>\s*([\d/: ]+)/),
  );
  const protocol = textOf(
    html.match(/Protocolo de Autoriza[cç][aã]o:\s*<\/strong>\s*(\d+)/),
  );
  const accessKey =
    textOf(html.match(/<span class="chave">([^<]*)<\/span>/))?.replace(
      /\s+/g,
      '',
    ) ?? null;

  return {
    store: { name: storeName, cnpj, address },
    items,
    totals: { itemCount, subtotal, discount, total },
    payment,
    note: { number, series, emittedAt, protocol, accessKey },
  };
}

Deno.serve(async (req) => {
  const jwt = (req.headers.get('Authorization') ?? '').replace('Bearer ', '');
  const { data: { user } } = await admin.auth.getUser(jwt);
  if (!user) return new Response('unauthorized', { status: 401 });

  let body: { url?: string };
  try {
    body = await req.json();
  } catch {
    return new Response('json invalido', { status: 400 });
  }

  if (!body.url) {
    return new Response('campo "url" obrigatorio', { status: 400 });
  }

  let target: URL;
  try {
    target = new URL(body.url);
  } catch {
    return new Response('url invalida', { status: 400 });
  }

  if (!ALLOWED_HOSTS.has(target.hostname)) {
    return new Response(
      JSON.stringify({
        error: 'estado_nao_suportado',
        message:
          `Portal "${target.hostname}" ainda não foi validado -- só Paraná por enquanto.`,
      }),
      { status: 422, headers: { 'Content-Type': 'application/json' } },
    );
  }

  let html: string;
  try {
    const res = await fetch(target, {
      headers: {
        'User-Agent': 'CompraFacil/1.0 (consulta NFC-e do proprio usuario)',
      },
      signal: AbortSignal.timeout(15000),
    });
    if (!res.ok) {
      return new Response(
        JSON.stringify({ error: 'consulta_falhou', status: res.status }),
        { status: 502, headers: { 'Content-Type': 'application/json' } },
      );
    }
    html = await res.text();
  } catch (e) {
    return new Response(
      JSON.stringify({ error: 'consulta_falhou', message: String(e) }),
      { status: 502, headers: { 'Content-Type': 'application/json' } },
    );
  }

  const parsed = parseNfceHtml(html);
  if (parsed.items.length === 0 || !parsed.store.name) {
    return new Response(
      JSON.stringify({
        error: 'formato_inesperado',
        message:
          'Não achamos os itens nessa página -- o layout do portal pode ter mudado.',
      }),
      { status: 422, headers: { 'Content-Type': 'application/json' } },
    );
  }

  return new Response(JSON.stringify(parsed), {
    headers: { 'Content-Type': 'application/json' },
  });
});
