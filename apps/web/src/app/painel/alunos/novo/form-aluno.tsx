"use client";

import { useState, useTransition } from "react";
import { cadastrarAluno, type DadosAluno } from "../acoes";
import { Botao, Campo, Erro } from "@/components/ui";

type Modalidade = { id: string; nome: string; gradua: boolean };
type Nivel = { id: string; modalidade_id: string; nome: string; infantil: boolean; max_graus: number };
type Contato = DadosAluno["contatos"][number];

const contatoVazio = (): Contato => ({ nome: "", telefone: "", parentesco: "", email: "", responsavel_legal: false });

function ehMenor(dataNascimento: string) {
  if (!dataNascimento) return false;
  const dezoitoAnos = new Date(dataNascimento);
  dezoitoAnos.setFullYear(dezoitoAnos.getFullYear() + 18);
  return dezoitoAnos > new Date();
}

const estiloSelect = "h-12 rounded-md border border-tinta/30 bg-white px-3 text-base";

export function FormAluno({ modalidades, niveis }: { modalidades: Modalidade[]; niveis: Nivel[] }) {
  const [enviando, iniciar] = useTransition();
  const [erro, setErro] = useState<string | null>(null);
  const [dataNascimento, setDataNascimento] = useState("");
  const [escolhidas, setEscolhidas] = useState<Record<string, { nivel_id: string; grau: number; desde: string }>>({});
  const [contatos, setContatos] = useState<Contato[]>([contatoVazio()]);

  const menor = ehMenor(dataNascimento);

  function alternarModalidade(id: string) {
    setEscolhidas((atual) => {
      const novo = { ...atual };
      if (novo[id]) delete novo[id];
      else novo[id] = { nivel_id: "", grau: 0, desde: "" };
      return novo;
    });
  }

  function atualizarContato(i: number, campo: keyof Contato, valor: string | boolean) {
    setContatos((atual) => atual.map((c, j) => (j === i ? { ...c, [campo]: valor } : c)));
  }

  function enviar(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const form = new FormData(e.currentTarget);
    setErro(null);
    if (menor && !contatos.some((c) => c.responsavel_legal && c.telefone.trim())) {
      setErro("Aluno menor de idade: marque um contato como responsável legal.");
      return;
    }
    const dados: DadosAluno = {
      nome: String(form.get("nome") ?? ""),
      data_nascimento: dataNascimento,
      telefone: String(form.get("telefone") ?? ""),
      email: String(form.get("email") ?? ""),
      modalidades: Object.entries(escolhidas).map(([modalidade_id, m]) => ({ modalidade_id, ...m })),
      contatos,
    };
    iniciar(async () => {
      const resultado = await cadastrarAluno(dados);
      if (resultado?.erro) setErro(resultado.erro);
    });
  }

  return (
    <form onSubmit={enviar} className="flex max-w-3xl flex-col gap-12">
      <fieldset className="flex flex-col gap-4">
        <legend className="mb-4 font-titulo text-2xl font-bold">Dados do aluno</legend>
        <Campo rotulo="Nome completo" id="nome" autoComplete="off" required />
        <div className="grid gap-4 sm:grid-cols-3">
          <Campo rotulo="Data de nascimento" id="data_nascimento" type="date" value={dataNascimento} onChange={(e) => setDataNascimento(e.target.value)} />
          <Campo rotulo="Telefone (WhatsApp)" id="telefone" type="tel" placeholder="(11) 99999-9999" />
          <Campo rotulo="E-mail" id="email" type="email" />
        </div>
        {menor && (
          <p className="rounded-md bg-tinta/5 px-3 py-2 text-sm text-texto">
            Menor de idade: será preciso um responsável legal nos contatos abaixo.
          </p>
        )}
      </fieldset>

      <fieldset className="flex flex-col gap-4">
        <legend className="mb-4 font-titulo text-2xl font-bold">Modalidades e faixa</legend>
        {modalidades.map((m) => {
          const escolhida = escolhidas[m.id];
          const opcoes = niveis.filter((n) => n.modalidade_id === m.id);
          const nivelAtual = opcoes.find((n) => n.id === escolhida?.nivel_id);
          return (
            <div key={m.id} className="flex flex-col gap-4 border-t border-linha pt-4">
              <label className="flex items-center gap-3 font-semibold">
                <input type="checkbox" checked={Boolean(escolhida)} onChange={() => alternarModalidade(m.id)} className="h-5 w-5 accent-vermelho" />
                {m.nome}
              </label>
              {escolhida && m.gradua && opcoes.length > 0 && (
                <div className="grid gap-4 pl-8 sm:grid-cols-3">
                  <label className="flex flex-col gap-2 text-sm font-medium">
                    Faixa atual
                    <select
                      className={estiloSelect}
                      value={escolhida.nivel_id}
                      onChange={(e) => setEscolhidas({ ...escolhidas, [m.id]: { ...escolhida, nivel_id: e.target.value, grau: 0 } })}
                    >
                      <option value="">Sem faixa / iniciante</option>
                      <optgroup label="Kids">
                        {opcoes.filter((n) => n.infantil).map((n) => <option key={n.id} value={n.id}>{n.nome}</option>)}
                      </optgroup>
                      <optgroup label="Adulto">
                        {opcoes.filter((n) => !n.infantil).map((n) => <option key={n.id} value={n.id}>{n.nome}</option>)}
                      </optgroup>
                    </select>
                  </label>
                  {nivelAtual && nivelAtual.max_graus > 0 && (
                    <label className="flex flex-col gap-2 text-sm font-medium">
                      Graus
                      <select
                        className={estiloSelect}
                        value={escolhida.grau}
                        onChange={(e) => setEscolhidas({ ...escolhidas, [m.id]: { ...escolhida, grau: Number(e.target.value) } })}
                      >
                        {Array.from({ length: nivelAtual.max_graus + 1 }, (_, g) => (
                          <option key={g} value={g}>{g === 0 ? "Nenhum" : `${g}º grau`}</option>
                        ))}
                      </select>
                    </label>
                  )}
                  {nivelAtual && (
                    <Campo
                      rotulo="Recebeu em"
                      id={`desde-${m.id}`}
                      type="date"
                      value={escolhida.desde}
                      onChange={(e) => setEscolhidas({ ...escolhidas, [m.id]: { ...escolhida, desde: e.target.value } })}
                    />
                  )}
                </div>
              )}
            </div>
          );
        })}
      </fieldset>

      <fieldset className="flex flex-col gap-4">
        <legend className="mb-2 font-titulo text-2xl font-bold">Contatos de emergência</legend>
        <p className="text-sm text-texto">Em ordem: o primeiro é quem a academia liga primeiro.</p>
        {contatos.map((c, i) => (
          <div key={i} className="flex flex-col gap-4 border-t border-linha pt-4">
            <div className="grid gap-4 sm:grid-cols-2">
              <Campo rotulo={`Nome do contato ${i + 1}`} id={`contato-nome-${i}`} value={c.nome} onChange={(e) => atualizarContato(i, "nome", e.target.value)} />
              <Campo rotulo="Telefone" id={`contato-tel-${i}`} type="tel" value={c.telefone} onChange={(e) => atualizarContato(i, "telefone", e.target.value)} />
              <Campo rotulo="Parentesco" id={`contato-par-${i}`} placeholder="mãe, pai, cônjuge…" value={c.parentesco} onChange={(e) => atualizarContato(i, "parentesco", e.target.value)} />
              <Campo rotulo="E-mail (opcional)" id={`contato-email-${i}`} type="email" value={c.email} onChange={(e) => atualizarContato(i, "email", e.target.value)} />
            </div>
            <div className="flex flex-wrap items-center justify-between gap-3">
              <label className="flex items-center gap-3 text-sm">
                <input type="checkbox" checked={c.responsavel_legal} onChange={(e) => atualizarContato(i, "responsavel_legal", e.target.checked)} className="h-5 w-5 accent-vermelho" />
                É o responsável legal{menor ? " (obrigatório para menores)" : ""}
              </label>
              {contatos.length > 1 && (
                <button type="button" onClick={() => setContatos(contatos.filter((_, j) => j !== i))} className="text-sm text-suave hover:text-vermelho">
                  Remover contato
                </button>
              )}
            </div>
          </div>
        ))}
        {contatos.length < 5 && (
          <button type="button" onClick={() => setContatos([...contatos, contatoVazio()])} className="self-start text-sm font-semibold text-vermelho hover:text-vermelho-escuro">
            + Adicionar outro contato
          </button>
        )}
      </fieldset>

      <div className="flex flex-col gap-4 border-t-2 border-tinta pt-6">
        <p className="text-sm text-texto">
          A ficha de saúde (plano, alergias, tipo sanguíneo) é preenchida pelo próprio aluno ou responsável, com consentimento, pelo app.
        </p>
        <Erro mensagem={erro} />
        <Botao type="submit" disabled={enviando}>{enviando ? "Salvando…" : "Cadastrar aluno"}</Botao>
      </div>
    </form>
  );
}
