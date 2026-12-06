# Gelinski Contabilidade — Simulador da Reforma Tributária (online)

## O que está incluído
- `index.html`: simulador com identidade visual escura/dourada, comparação de regimes, projeção 2026–2033 e exportação PowerPoint.
- `config.js`: URL e chave pública do Supabase (preencher antes de publicar).
- `supabase/schema.sql`: tabela de perfis, aprovação de acesso, RLS e criação automática de perfil.
- `supabase/functions/admin-create-user/index.ts`: cadastro administrativo protegido no servidor.

## Arquitetura e segurança
A autenticação usa Supabase Auth (e-mail/senha). Todo novo cadastro fica `pending`. O usuário só visualiza o simulador quando `access_status = approved`. Administradores aprovados podem aprovar, negar ou devolver para pendente. A permissão é validada por RLS no banco; não basta ocultar botões no navegador.

A chave `anon/publishable` pode estar no `config.js`. **Nunca** coloque `service_role` no HTML, JavaScript do navegador ou repositório público. A função Edge recebe a chave administrativa apenas pelo ambiente seguro do Supabase.

## Publicação passo a passo

### 1. Criar projeto Supabase
1. Crie um projeto em https://supabase.com/.
2. Em Project Settings → API, copie Project URL e a chave pública `anon`/`publishable`.
3. Abra SQL Editor e execute todo o conteúdo de `supabase/schema.sql`.
4. Em Authentication → URL Configuration, configure o Site URL e Redirect URLs para o domínio onde o site ficará hospedado.
5. Em Authentication → Providers → Email, configure confirmação de e-mail e SMTP de produção conforme a política desejada.

### 2. Configurar o frontend
Edite `config.js`:
```js
window.GELINSKI_CONFIG = {
  SUPABASE_URL: "https://SEU-PROJETO.supabase.co",
  SUPABASE_ANON_KEY: "SUA-CHAVE-PUBLICA"
};
```
Não use a chave `service_role`.

### 3. Criar o primeiro administrador
1. Publique o site e solicite cadastro com seu e-mail.
2. Confirme a conta se o Supabase exigir confirmação.
3. No painel Supabase → Authentication → Users, copie o UUID da sua conta.
4. No SQL Editor, execute:
```sql
update public.profiles
set role = 'admin', access_status = 'approved'
where id = 'UUID-DA-SUA-CONTA';
```
5. Saia e entre novamente. O botão “Administrar acessos” aparecerá.

### 4. Implantar a função segura de cadastro administrativo
Instale o Supabase CLI e autentique:
```bash
supabase login
supabase link --project-ref SEU_PROJECT_REF
supabase functions deploy admin-create-user
```
A função usa as variáveis gerenciadas pelo Supabase: `SUPABASE_URL`, `SUPABASE_ANON_KEY` e `SUPABASE_SERVICE_ROLE_KEY`. Não copie a service role para o site.

### 5. Hospedar o site
Pode usar Netlify, Vercel, Cloudflare Pages ou hospedagem estática tradicional:
- Publique `index.html` e `config.js` na mesma pasta/raiz do site.
- Publique também o arquivo do selo já incorporado no HTML (não é necessário arquivo de imagem separado).
- O domínio deve estar cadastrado nas Redirect URLs do Supabase.
- O site precisa de internet para carregar Tailwind, Chart.js, PptxGenJS e Supabase JS via CDN.

## Fluxo de usuários
- Cadastro público: cria conta e perfil com status `pending`.
- Login: consulta perfil; somente `approved` entra.
- Admin: lista contas e altera `pending`, `approved` ou `denied`.
- Cadastro pelo admin: chama Edge Function autenticada, que valida o perfil administrador no banco e cria o usuário como pendente.

## Antes de colocar em produção
- Configure SMTP próprio no Supabase para entrega confiável de e-mails.
- Ative proteção contra senhas vazadas e limites de tentativa disponíveis no plano/projeto.
- Restrinja CORS da Edge Function ao domínio definitivo (substitua `*` em `Access-Control-Allow-Origin`).
- Use HTTPS.
- Faça backup e teste com uma conta comum, uma pendente, uma negada e uma administradora.
- Revise as regras fiscais e cálculos com profissional habilitado; o simulador é estimativo.
- O painel de administração controla o acesso ao simulador, mas não armazena histórico de simulações em banco. Os cálculos atuais são executados no navegador do usuário.

## Limitação importante
Não existe autenticação segura real usando apenas um HTML estático. Esta entrega inclui frontend, banco com RLS e função de servidor. Para ficar operacional online, é necessário criar/configurar o projeto Supabase, inserir as credenciais públicas, executar o SQL e implantar a Edge Function.
