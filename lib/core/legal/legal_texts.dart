/// Textos legais do Lista Fácil (exigências da Play Store).
/// Versões HTML para hospedagem pública: docs/legal/.
library;

const kPrivacyPolicyTitle = 'Política de Privacidade';
const kPrivacyPolicy = '''
Última atualização: junho de 2026

O Lista Fácil é um aplicativo de listas de compras compartilhadas em família.
Esta política descreve quais dados coletamos e como os usamos.

DADOS QUE COLETAMOS

• Conta: seu e-mail (cadastro próprio ou login Google) — usado apenas para
  autenticação e sincronização.
• Dados do app: listas, itens, preços, estoque, fotos de produtos, orçamentos
  e lembretes — armazenados no seu aparelho e, quando você usa uma conta,
  sincronizados com nossos servidores (Supabase) para compartilhamento com
  a sua família.
• Token de notificação: um identificador do aparelho (Firebase) usado
  exclusivamente para entregar notificações de lembretes e atividade
  da família.
• Preços comunitários: quando você conclui uma compra informando o mercado,
  os preços de produtos com código de barras são publicados de forma
  100% ANÔNIMA (apenas código de barras, nome do produto, mercado e preço —
  sem qualquer vínculo com você ou sua família) para alimentar o comparador
  de preços de todos os usuários.

O QUE NÃO FAZEMOS

• Não vendemos seus dados.
• Não exibimos anúncios.
• Não compartilhamos seus dados com terceiros além dos provedores de
  infraestrutura (Supabase e Google Firebase), que os processam apenas
  para o funcionamento do app.

COMPARTILHAMENTO EM FAMÍLIA

Ao entrar numa família (por código de convite), suas listas, estoque e
preços ficam visíveis para os demais membros dessa família — esse é o
propósito do app.

EXCLUSÃO DE DADOS

Você pode excluir sua conta e todos os seus dados a qualquer momento em:
Conta e privacidade → Excluir minha conta. Famílias nas quais você é o
único membro são apagadas integralmente. A exclusão é imediata e
irreversível. Os preços comunitários, por serem anônimos, não são
vinculáveis a você.

MODO SEM CONTA

Usando o app sem conta, todos os dados ficam exclusivamente no seu
aparelho e nada é enviado aos nossos servidores.

CONTATO

Dúvidas sobre privacidade: jucimarrochadev@gmail.com
''';

const kTermsTitle = 'Termos de Uso';
const kTerms = '''
Última atualização: junho de 2026

1. O Lista Fácil é fornecido "como está", sem garantias de qualquer tipo.
   Os preços registrados (inclusive comunitários) são informativos e podem
   estar desatualizados ou incorretos.

2. Você é responsável pelo conteúdo que registra (nomes, fotos,
   observações) e por manter seu código de convite familiar em segurança —
   quem o possui acessa as listas da família.

3. É proibido usar o app para publicar conteúdo ilegal ou abusar dos
   recursos comunitários (ex.: registrar preços falsos deliberadamente).
   Contas que abusarem podem ser removidas.

4. O serviço de sincronização pode ser alterado, suspenso ou descontinuado;
   nesse caso, seus dados locais permanecem no aparelho e podem ser
   exportados (Backup).

5. Ao usar o app, você concorda com estes termos e com a Política de
   Privacidade.

Contato: jucimarrochadev@gmail.com
''';
