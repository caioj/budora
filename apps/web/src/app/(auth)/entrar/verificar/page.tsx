"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { criarClienteNavegador } from "@/lib/supabase/client";
import { Botao, Campo, Erro, TelaAuth } from "@/components/ui";

/** Segunda etapa do login: código do app autenticador. */
export default function VerificarDoisFatores() {
  const router = useRouter();
  const [codigo, setCodigo] = useState("");
  const [erro, setErro] = useState<string | null>(null);
  const [enviando, setEnviando] = useState(false);

  async function verificar(e: React.FormEvent) {
    e.preventDefault();
    setEnviando(true);
    setErro(null);
    const supabase = criarClienteNavegador();

    const { data: lista } = await supabase.auth.mfa.listFactors();
    const fator = lista?.totp?.[0];
    if (!fator) {
      router.replace("/entrar/configurar-2fa");
      return;
    }

    const { error } = await supabase.auth.mfa.challengeAndVerify({ factorId: fator.id, code: codigo.trim() });
    setEnviando(false);
    if (error) {
      setErro("Código incorreto ou expirado. Use o código que está aparecendo agora.");
      return;
    }
    router.replace("/painel");
    router.refresh();
  }

  return (
    <TelaAuth titulo="Digite o código">
      <p className="text-texto leading-relaxed">Abra o app autenticador no celular e digite o código da Budora.</p>
      <form onSubmit={verificar} className="flex flex-col gap-4">
        <Campo
          rotulo="Código de 6 dígitos"
          id="codigo"
          inputMode="numeric"
          autoComplete="one-time-code"
          pattern="[0-9]{6}"
          maxLength={6}
          value={codigo}
          onChange={(e) => setCodigo(e.target.value)}
          autoFocus
          required
        />
        <Erro mensagem={erro} />
        <Botao type="submit" disabled={enviando}>
          {enviando ? "Verificando…" : "Entrar"}
        </Botao>
      </form>
    </TelaAuth>
  );
}
