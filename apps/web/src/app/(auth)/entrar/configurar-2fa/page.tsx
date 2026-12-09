"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { criarClienteNavegador } from "@/lib/supabase/client";
import { Botao, Campo, Erro, TelaAuth } from "@/components/ui";

/**
 * Cadastro do app autenticador (Google Authenticator, Authy, 1Password...).
 * Obrigatório para acessar o painel: protege os dados dos alunos mesmo
 * se a senha do dono vazar.
 */
export default function ConfigurarDoisFatores() {
  const router = useRouter();
  const [fator, setFator] = useState<{ id: string; qr: string; segredo: string } | null>(null);
  const [codigo, setCodigo] = useState("");
  const [erro, setErro] = useState<string | null>(null);
  const [enviando, setEnviando] = useState(false);

  useEffect(() => {
    const supabase = criarClienteNavegador();
    (async () => {
      // Remove tentativas anteriores que não foram concluídas
      const { data: lista } = await supabase.auth.mfa.listFactors();
      for (const f of lista?.all ?? []) {
        if (f.status === "unverified") await supabase.auth.mfa.unenroll({ factorId: f.id });
      }
      if ((lista?.totp ?? []).length > 0) {
        router.replace("/entrar/verificar");
        return;
      }
      const { data, error } = await supabase.auth.mfa.enroll({
        factorType: "totp",
        friendlyName: `Budora ${new Date().toISOString()}`,
      });
      if (error || !data) {
        setErro("Não foi possível iniciar a configuração. Recarregue a página.");
        return;
      }
      setFator({ id: data.id, qr: data.totp.qr_code, segredo: data.totp.secret });
    })();
  }, [router]);

  async function confirmar(e: React.FormEvent) {
    e.preventDefault();
    if (!fator) return;
    setEnviando(true);
    setErro(null);
    const supabase = criarClienteNavegador();
    const { error } = await supabase.auth.mfa.challengeAndVerify({ factorId: fator.id, code: codigo.trim() });
    setEnviando(false);
    if (error) {
      setErro("Código incorreto. Confira o código atual no app e tente de novo.");
      return;
    }
    router.replace("/painel");
    router.refresh();
  }

  return (
    <TelaAuth titulo="Proteja sua conta">
      <ol className="flex flex-col gap-2 text-texto leading-relaxed list-decimal pl-5">
        <li>Abra um app autenticador no celular (Google Authenticator, Authy ou 1Password).</li>
        <li>Escaneie o QR code abaixo.</li>
        <li>Digite o código de 6 dígitos que aparecer.</li>
      </ol>

      {fator ? (
        <div className="flex flex-col items-center gap-3 rounded-md border border-linha bg-white p-5">
          {/* O QR code vem do Supabase como imagem SVG */}
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={fator.qr} alt="QR code para o app autenticador" width={180} height={180} />
          <details className="text-xs text-suave">
            <summary className="cursor-pointer">Não consegue escanear?</summary>
            <p className="mt-2 break-all font-mono">{fator.segredo}</p>
          </details>
        </div>
      ) : (
        !erro && <p className="text-suave">Gerando QR code…</p>
      )}

      <form onSubmit={confirmar} className="flex flex-col gap-4">
        <Campo
          rotulo="Código de 6 dígitos"
          id="codigo"
          inputMode="numeric"
          autoComplete="one-time-code"
          pattern="[0-9]{6}"
          maxLength={6}
          value={codigo}
          onChange={(e) => setCodigo(e.target.value)}
          required
        />
        <Erro mensagem={erro} />
        <Botao type="submit" disabled={!fator || enviando}>
          {enviando ? "Confirmando…" : "Ativar verificação"}
        </Botao>
      </form>
    </TelaAuth>
  );
}
