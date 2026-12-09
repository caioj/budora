import Link from "next/link";
import { calcularIdade, exigirAcademia } from "@/lib/academia";

type Linha = {
  id: string;
  nome: string;
  data_nascimento: string | null;
  ativo: boolean;
  aluno_modalidades: { modalidade_id: string; modalidades: { nome: string } | null }[];
};

export default async function ListaAlunos({ searchParams }: PageProps<"/painel/alunos">) {
  const params = await searchParams;
  const busca = typeof params.q === "string" ? params.q.trim() : "";
  const status = params.status === "inativos" || params.status === "todos" ? params.status : "ativos";
  const modalidade = typeof params.modalidade === "string" ? params.modalidade : "";

  const { supabase, academia } = await exigirAcademia();

  // "!inner" faz o filtro por modalidade valer para a lista de alunos
  let consulta = supabase
    .from("alunos")
    .select(`id, nome, data_nascimento, ativo, aluno_modalidades${modalidade ? "!inner" : ""}(modalidade_id, modalidades(nome))`)
    .eq("academia_id", academia.id)
    .order("nome");

  if (status !== "todos") consulta = consulta.eq("ativo", status === "ativos");
  if (modalidade) consulta = consulta.eq("aluno_modalidades.modalidade_id", modalidade);
  // Escapa % e _ para a busca ser literal
  if (busca) consulta = consulta.ilike("nome", `%${busca.replace(/[%_\\]/g, "\\$&")}%`);

  const [{ data: alunos }, { data: modalidades }, { data: faixas }] = await Promise.all([
    consulta.returns<Linha[]>(),
    supabase.from("modalidades").select("id, nome").eq("academia_id", academia.id).order("nome"),
    supabase.from("alunos_faixa_atual").select("aluno_id, faixa, grau, cor_hex").eq("academia_id", academia.id),
  ]);

  const faixaPorAluno = new Map<string, { faixa: string; grau: number; cor_hex: string | null }[]>();
  for (const f of faixas ?? []) {
    faixaPorAluno.set(f.aluno_id, [...(faixaPorAluno.get(f.aluno_id) ?? []), f]);
  }

  return (
    <>
      <div className="flex flex-wrap items-end justify-between gap-4">
        <h1 className="font-titulo text-5xl font-bold tracking-tight">Alunos</h1>
        <Link href="/painel/alunos/novo" className="rounded-md bg-vermelho px-5 py-3 font-semibold text-white hover:bg-vermelho-escuro">
          Cadastrar aluno
        </Link>
      </div>

      {/* Filtros: um formulário GET simples, funciona até sem JavaScript */}
      <form className="flex flex-wrap items-end gap-3 text-sm">
        <label className="flex flex-col gap-1">
          Buscar
          <input name="q" defaultValue={busca} placeholder="Nome do aluno" className="h-11 w-64 rounded-md border border-tinta/30 bg-white px-3" />
        </label>
        <label className="flex flex-col gap-1">
          Modalidade
          <select name="modalidade" defaultValue={modalidade} className="h-11 rounded-md border border-tinta/30 bg-white px-3">
            <option value="">Todas</option>
            {modalidades?.map((m) => <option key={m.id} value={m.id}>{m.nome}</option>)}
          </select>
        </label>
        <label className="flex flex-col gap-1">
          Status
          <select name="status" defaultValue={status} className="h-11 rounded-md border border-tinta/30 bg-white px-3">
            <option value="ativos">Ativos</option>
            <option value="inativos">Inativos</option>
            <option value="todos">Todos</option>
          </select>
        </label>
        <button className="h-11 rounded-md border border-tinta px-4 font-semibold hover:bg-tinta hover:text-papel">Filtrar</button>
      </form>

      {alunos && alunos.length > 0 ? (
        <div className="overflow-x-auto">
          <table className="w-full min-w-[640px] border-collapse text-left">
            <thead>
              <tr className="border-b-2 border-tinta text-sm text-suave">
                <th className="py-3 pr-4 font-medium">Nome</th>
                <th className="py-3 pr-4 font-medium">Idade</th>
                <th className="py-3 pr-4 font-medium">Modalidades</th>
                <th className="py-3 pr-4 font-medium">Faixa</th>
                <th className="py-3 font-medium">Status</th>
              </tr>
            </thead>
            <tbody>
              {alunos.map((a) => (
                <tr key={a.id} className="border-b border-linha">
                  <td className="py-3 pr-4">
                    <Link href={`/painel/alunos/${a.id}`} className="font-semibold hover:text-vermelho">{a.nome}</Link>
                  </td>
                  <td className="py-3 pr-4 text-texto">{calcularIdade(a.data_nascimento) ?? "—"}</td>
                  <td className="py-3 pr-4 text-texto">
                    {a.aluno_modalidades.map((m) => m.modalidades?.nome).filter(Boolean).join(", ")}
                  </td>
                  <td className="py-3 pr-4">
                    {(faixaPorAluno.get(a.id) ?? []).map((f) => (
                      <span key={f.faixa} className="mr-3 inline-flex items-center gap-2 text-sm">
                        <span className="h-3 w-6 rounded-sm border border-tinta/20" style={{ background: f.cor_hex ?? "#ccc" }} aria-hidden="true" />
                        {f.faixa}{f.grau > 0 ? ` · ${f.grau}º grau` : ""}
                      </span>
                    ))}
                  </td>
                  <td className="py-3 text-sm">
                    {a.ativo ? <span className="text-verde">Ativo</span> : <span className="text-suave">Inativo</span>}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : (
        <p className="border-t border-linha pt-6 text-texto">
          {busca || modalidade || status !== "ativos" ? "Nenhum aluno encontrado com esses filtros." : "Nenhum aluno cadastrado ainda."}
        </p>
      )}
    </>
  );
}
