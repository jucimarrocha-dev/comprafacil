/// Conteúdo do "Como faço?" contextual — ver core/widgets/help_button.dart.
///
/// Existe porque o onboarding em carrossel era visto uma vez e esquecido:
/// a pessoa ainda não tinha o problema que aquele slide resolvia. Aqui a
/// ajuda chega no momento em que a dúvida existe, na tela onde ela existe.
const Map<String, ({String title, String body})> kHelpContent = {
  'lists': (
    title: 'Como uso as listas?',
    body: 'Toque em "Nova lista" para criar uma. Dentro dela, adicione '
        'itens pelo nome, por voz ou escaneando o código de barras. No '
        'mercado, ative o Modo Mercado para marcar item por item — os '
        'preços entram automaticamente no histórico. O botão ✨ monta uma '
        'lista sozinha com o que está acabando no estoque.',
  ),
  'inventory': (
    title: 'Como funciona o estoque?',
    body: 'Toda compra concluída entra aqui automaticamente. Ajuste a '
        'quantidade com +/-, e defina um mínimo — quando bater, o item '
        'aparece como "acabando" e pode ser adicionado à próxima lista '
        'com um toque.',
  ),
  'prices': (
    title: 'Como comparo preços?',
    body: 'Busque um produto para ver onde ele saiu mais barato — nas '
        'suas próprias compras e na comunidade do CompraFacil (quando o '
        'produto tem código de barras). Quanto mais compras você registra '
        'com o mercado, melhor fica a comparação.',
  ),
  'budget': (
    title: 'Como funciona o orçamento?',
    body: 'Defina um limite para o mês. O gasto real soma as compras '
        'concluídas — você recebe um aviso em 80%, 90% e 100% do limite.',
  ),
  'reports': (
    title: 'O que mostra o resumo?',
    body: 'Quanto você gastou por categoria, por mercado, os produtos '
        'mais comprados e a evolução mês a mês. Navegue entre os meses '
        'para comparar.',
  ),
  'list_detail': (
    title: 'Como adiciono itens?',
    body: 'Digite o nome (o app sugere pelo seu histórico), ou toque no '
        'código de barras para escanear — preço, categoria e até a foto '
        'do produto vêm automáticos quando disponíveis. Toque no avatar '
        'do item para ver a ficha do produto: marca, foto e histórico de '
        'preço.',
  ),
  'family': (
    title: 'Como convido minha família?',
    body: 'Compartilhe o código de convite — a pessoa cria a conta dela '
        'e usa "Entrar com código". Só o dono da família pode remover '
        'alguém ou gerar um novo código (o que invalida o antigo na '
        'hora, útil se o código vazou).',
  ),
  'reminders': (
    title: 'Como funcionam os lembretes?',
    body: 'Crie lembretes manuais com data e hora, ou ative os '
        'preditivos: o app aprende a frequência de compra de cada '
        'produto e avisa antes de acabar.',
  ),
};
