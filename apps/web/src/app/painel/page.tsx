import Link from "next/link";
import { obterSessaoDono } from "@/lib/academia";
import { FormNovaAcademia } from "./form-academia";
import { adicionarMuayThai } from "./acoes";

export default async function Painel() {
  const { supabase, nome, academia } = await obterSessaoDono();
  const primeiroNome = nome.split(" ")[0];

  if (!academia) {
    return (
      <>
        <div className="flex flex-col gap-3">
          <p className="text-sm text-suave">Bem-vindo, {primeiroNome}</p>
          <h1 className="font-titulo text-5xl font-bold tracking-tight">Vamos criar sua academia</h1>
          <p className="max-w-xl text-texto">Você será o dono. Depois poderá convidar professores e cadastrar alunos.</p>
        </div>
        <FormNovaAcademia />
      </>
    );
  }

  const [{ count: alunosAtivos }, { data: modalidades }] = await Promise.all([
    supabase.from("alunos").select("id", { count: "exact", head: true }).eq("academia_id", academia.id).eq("ativo", true),
    supabase.from("modalidades").select("id, nome, tipo").eq("academia_id", academia.id).order("nome"),
  ]);
  const temMuayThai = modalidades?.some((m) => m.tipo === "muay_thai");

  const modulos = [
    { nome: "Alunos", detalhe: `${alunosAtivos ?? 0} ativos`, href: "/painel/alunos" },
    { nome: "Turmas", detalhe: "Em construção" },
    { nome: "Graduações", detalhe: "Em construção" },
    { nome: "Financeiro", detalhe: "Em construção" },
  ];

  return (
    <>
      <div className="flex flex-col gap-2">
        <p className="text-sm text-suave">Olá, {primeiroNome}</p>
        <h1 className="font-titulo text-5xl font-bold tracking-tight">{academia.nome}</h1>
        <p className="text-sm text-suave">
          Modalidades: {modalidades?.length ? modalidades.map((m) => m.nome).join(" · ") : "nenhuma ainda"}
        </p>
      </div>

      <section className="grid gap-x-10 gap-y-8 sm:grid-cols-2 lg:grid-cols-4">
        {modulos.map((m, i) => {
          const conteudo = (
            <>
              <span className="font-titulo font-semibold text-vermelho">0{i + 1}</span>
              <h2 className="text-lg font-semibold">{m.nome}</h2>
              <p className="text-sm text-suave">{m.detalhe}</p>
            </>
          );
          return m.href ? (
            <Link key={m.nome} href={m.href} className="group flex flex-col gap-2 border-t-2 border-tinta pt-4 hover:border-vermelho">
              {conteudo}
            </Link>
          ) : (
            <div key={m.nome} className="flex flex-col gap-2 border-t-2 border-linha pt-4">{conteudo}</div>
          );
        })}
      </section>

      {!temMuayThai && (
        <form action={adicionarMuayThai} className="flex flex-wrap items-center gap-4 border-t border-linha pt-6 text-sm">
          <span className="text-texto">Sua academia também tem muay thai?</span>
          <button className="rounded-md border border-tinta px-4 py-2 font-semibold hover:bg-tinta hover:text-papel">
            Adicionar muay thai
          </button>
        </form>
      )}
    </>
  );
}
