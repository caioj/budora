# Budora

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
| Outra academia | **nada** | **nada** | **nada** | **nada** |

Outras decisões:
- Cartões nunca passam pelo nosso banco: só o id da cobrança no Asaas.
- Alunos menores têm o consentimento do responsável registrado (LGPD, art. 14).
- Alterações em alunos, cobranças e graduações vão para a tabela `auditoria`.

As regras são testadas em `supabase/tests/rls_test.sql`, que simula dono, professor, aluno, responsável e o dono de outra academia.

## Rodando o banco localmente

1. Instale o [Supabase CLI](https://supabase.com/docs/guides/cli) e o Docker.
2. Na raiz do projeto: `npx supabase init` (aceite as opções padrão) e depois `npx supabase start`.
3. A migração em `supabase/migrations` é aplicada automaticamente.

Para rodar os testes de segurança num Postgres vazio:

```bash
DATABASE_URL=postgres://usuario:senha@localhost:5432/budora_teste pnpm db:test
```

## Roteiro

- [x] 1. Fundação do banco: tabelas, papéis e regras de segurança
- [ ] 1b. Painel web (Next.js) com login e verificação em duas etapas
- [ ] 2. Cadastros: academia, modalidades, turmas, alunos, responsáveis, planos
- [ ] 3. Presença: check-in por QR code e chamada do professor
- [ ] 4. Graduação: histórico e lista de aptos
- [ ] 5. Financeiro: mensalidades no Asaas e painel de adimplência
- [ ] 6. Comunicação: avisos e régua de cobrança no WhatsApp
- [ ] 7. Piloto com academias fundadoras
