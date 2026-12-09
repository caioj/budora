# Budora

[![CI](https://github.com/caioj/budora/actions/workflows/ci.yml/badge.svg)](https://github.com/caioj/budora/actions/workflows/ci.yml)

Sistema de gestão para academias de jiu-jitsu e muay thai: painel web para o dono, app para alunos e professores, graduação por faixas, presença e cobrança recorrente.

Projeto fullstack em TypeScript, construído do zero.

## Stack

| Camada | Tecnologia |
|---|---|
| Painel do dono + site | Next.js (Vercel) |
| App do aluno e do professor | Expo / React Native |
| Banco, login e arquivos | Supabase (Postgres + Auth + Row Level Security) |
| Pagamentos | Asaas (Pix, boleto, cartão recorrente, subcontas) |
| Mensagens | WhatsApp Business Cloud API |
| Monorepo | pnpm + Turborepo |

## Estrutura

```
apps/        painel web (Next.js) e app mobile (Expo)
packages/    código compartilhado: tipos do banco, validações, regras de graduação
supabase/
  migrations/  estrutura do banco, versionada
  tests/       testes das regras de segurança
scripts/     utilitários (ex.: rodar os testes do banco)
docs/        decisões de arquitetura
```

## Segurança

Toda tabela tem `academia_id`, e o próprio Postgres (Row Level Security) decide quem enxerga cada linha:

| Dado | Dono | Professor | Aluno | Responsável |
|---|---|---|---|---|
| Alunos da academia | todos | todos | só ele | só os filhos |
| Presença | todas | todas e registra | a própria e faz check-in | dos filhos |
| Graduações | todas | todas e concede | a própria | dos filhos |
| Financeiro | tudo | **nada** | o próprio | dos filhos |
| Contato de emergência | vê e edita | vê | vê e edita o seu | dos filhos |
| Ficha de saúde | vê | vê | preenche e consente | dos filhos |
| Outra academia | **nada** | **nada** | **nada** | **nada** |

Outras decisões:
- Cartões nunca passam pelo nosso banco: só o id da cobrança no Asaas.
- Alunos menores têm o consentimento do responsável registrado (LGPD, art. 14).
- A ficha de saúde é dado sensível (LGPD, art. 11): só existe com consentimento específico, só o aluno ou responsável a preenche, e apagá-la revoga o consentimento.
- Alterações em alunos, cobranças e graduações vão para a tabela `auditoria`.

As regras são testadas em `supabase/tests/rls_test.sql`, que simula dono, professor, aluno, responsável e o dono de outra academia.

## Aplicando o banco no Supabase

Pré-requisitos: [Node.js](https://nodejs.org) 20 ou mais novo e git.

```bash
git clone https://github.com/caioj/budora.git
cd budora
npx supabase login                      # abre o navegador para autorizar
npx supabase link --project-ref SEU_REF # pede a senha do banco
npx supabase db push --remote           # aplica as migrações no projeto, em ordem
```

`SEU_REF` é o código do projeto, que aparece na URL do painel do Supabase: `supabase.com/dashboard/project/SEU_REF`.

Para rodar os testes de segurança num Postgres vazio de teste (nunca no banco de produção):

```bash
DATABASE_URL=postgres://usuario:senha@localhost:5432/budora_teste pnpm db:test
```

## Rodando o painel web

1. Instale as dependências na raiz do projeto: `pnpm install` (se não tiver o pnpm: `npm install -g pnpm`).
2. Copie `apps/web/.env.example` para `apps/web/.env.local` e preencha com a URL e a chave **publishable** do seu projeto (Supabase › Project Settings › API Keys). Nunca use a chave `secret` no front-end.
3. No Supabase, em **Authentication › URL Configuration**, coloque `http://localhost:3000` como Site URL e adicione `http://localhost:3000/auth/confirmar` em Redirect URLs.
4. Rode `pnpm dev:web` e abra http://localhost:3000.

Fluxo de acesso: cadastro → confirmação por e-mail → configuração do app autenticador (2FA, obrigatória) → criação da academia → painel.

## Como o código evolui

- **Nunca editamos uma migração que já foi aplicada.** Cada mudança no banco é um arquivo novo em `supabase/migrations`, com data no nome. Assim o histórico mostra como o sistema cresceu, e qualquer banco pode ser recriado do zero.
- **Toda regra de acesso nova vem com teste** em `supabase/tests`. Se uma mudança futura abrir um buraco, o teste falha antes de chegar às academias.
- **Dados com regras diferentes ficam em tabelas diferentes** (ex.: ficha de saúde separada do cadastro), o que permite endurecer ou afrouxar o acesso a um tipo de dado sem mexer nos outros.
- **Regras de negócio ficam em `packages/`**, fora das telas, para o painel web e o app usarem a mesma lógica.

## Roteiro

- [x] 1. Fundação do banco: tabelas, papéis e regras de segurança
- [x] 1a. Contatos de emergência e ficha de saúde
- [x] 1b. Painel web (Next.js) com login, verificação em duas etapas obrigatória e criação da academia
- [x] 2a. Alunos: cadastro com modalidades, faixa, responsável legal e contatos de emergência; lista com filtros; ficha do aluno
- [ ] 2b. Cadastros: turmas, professores e planos
- [ ] 3. Presença: check-in por QR code e chamada do professor
- [ ] 4. Graduação: histórico e lista de aptos
- [ ] 5. Financeiro: mensalidades no Asaas e painel de adimplência
- [ ] 6. Comunicação: avisos e régua de cobrança no WhatsApp
- [ ] 7. Piloto com academias fundadoras
