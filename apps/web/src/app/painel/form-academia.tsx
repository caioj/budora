"use client";

import { useActionState } from "react";
import { criarAcademia } from "./acoes";
import { Botao, Campo, Erro } from "@/components/ui";

export function FormNovaAcademia() {
  const [estado, acao, enviando] = useActionState(criarAcademia, undefined);

  return (
    <form action={acao} className="flex max-w-md flex-col gap-4">
      <Campo rotulo="Nome da academia" id="nome" placeholder="Ex.: Academia Leão de Ouro" required />
      <label className="flex items-center gap-3 text-sm">
        <input type="checkbox" name="jiuJitsu" defaultChecked className="h-5 w-5 accent-vermelho" />
        Jiu-jitsu, já com as faixas adulto e kids
      </label>
      <label className="flex items-center gap-3 text-sm">
        <input type="checkbox" name="muayThai" className="h-5 w-5 accent-vermelho" />
        Muay thai
      </label>
      <Erro mensagem={estado?.erro} />
      <Botao type="submit" disabled={enviando}>
        {enviando ? "Criando…" : "Criar academia"}
      </Botao>
    </form>
  );
}
