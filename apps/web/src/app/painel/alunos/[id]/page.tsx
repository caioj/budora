import Link from "next/link";
import { notFound } from "next/navigation";
import { calcularIdade, exigirAcademia, formatarData } from "@/lib/academia";
import { alterarStatusAluno } from "../acoes";

export default async function FichaAluno({ params }: PageProps<"/painel/alunos/[id]">) {
  const { id } = await params;
  // Evita consulta com id malformado
  if (!/^[0-9a-f-]{36}$/i.test(id)) notFound();

  const { supabase, academia } = await exigirAcademia();

  const [{ data: aluno }, { data: modalidades }, { data: historico }, { data: contatos }, { data: saude }] =
    await Promise.all([
      supabase.from("alunos").select("id, nome, data_nascimento, telefone, email, ativo, criado_em").eq("id", id).eq("academia_id", academia.id).maybeSingle(),
      supabase.from("aluno_modalidades").select("desde, modalidades(nome)").eq("aluno_id", id),
      supabase.from("graduacoes").select("id, data, grau, modalidades(nome), niveis_graduacao(nome, cor_hex)").eq("aluno_id", id).order("data", { ascending: false }),
      supabase.from("contatos_emergencia").select("id, nome, telefone, parentesco, email, responsavel_legal, prioridade").eq("aluno_id", id).order("prioridade"),
      supabase.from("fichas_saude").select("*").eq("aluno_id", id).maybeSingle(),
    ]);

  // Sem acesso ou inexistente: mesma resposta (não revela se o id existe)
  if (!aluno) notFound();

  const idade = calcularIdade(aluno.data_nascimento);
  const alternar = alterarStatusAluno.bind(null, aluno.id, !aluno.ativo);
  type Rel<T> = T | null;

  return (
    <>
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div className="flex flex-col gap-2">
          <Link href="/painel/alunos" className="text-sm text-suave hover:text-tinta">← Alunos</Link>
          <h1 className="font-titulo text-5xl font-bold tracking-tight">{aluno.nome}</h1>
          <p className="text-texto">
            {idade !== null ? `${idade} anos · ` : ""}
            {aluno.ativo ? <span className="text-verde">Ativo</span> : <span className="text-suave">Inativo</span>}
            {" · "}aluno desde {formatarData(aluno.criado_em.slice(0, 10))}
          </p>
        </div>
        <form action={alternar}>
          <button className="rounded-md border border-tinta px-4 py-2 text-sm font-semibold hover:bg-tinta hover:text-papel">
            {aluno.ativo ? "Marcar como inativo" : "Reativar aluno"}
          </button>
        </form>
      </div>

      <div className="grid gap-x-12 gap-y-10 lg:grid-cols-2">
        <section className="flex flex-col gap-3 border-t-2 border-tinta pt-4">
          <h2 className="font-titulo text-xl font-bold">Contato</h2>
          <p className="text-texto">Telefone: {aluno.telefone ?? "—"}</p>
          <p className="text-texto">E-mail: {aluno.email ?? "—"}</p>
          <p className="text-texto">Nascimento: {formatarData(aluno.data_nascimento)}</p>
        </section>

        <section className="flex flex-col gap-3 border-t-2 border-tinta pt-4">
          <h2 className="font-titulo text-xl font-bold">Modalidades e faixas</h2>
          <p className="text-texto">
            {modalidades?.map((m) => (m.modalidades as unknown as Rel<{ nome: string }>)?.nome).join(" · ") || "—"}
          </p>
          {historico && historico.length > 0 ? (
            <ul className="flex flex-col gap-2">
              {historico.map((g) => {
                const nivel = g.niveis_graduacao as unknown as Rel<{ nome: string; cor_hex: string | null }>;
                const mod = g.modalidades as unknown as Rel<{ nome: string }>;
                return (
                  <li key={g.id} className="flex items-center gap-3 text-sm">
                    <span className="h-3 w-6 rounded-sm border border-tinta/20" style={{ background: nivel?.cor_hex ?? "#ccc" }} aria-hidden="true" />
                    <span className="font-medium">{nivel?.nome}{g.grau > 0 ? ` · ${g.grau}º grau` : ""}</span>
                    <span className="text-suave">{mod?.nome} · {formatarData(g.data)}</span>
                  </li>
                );
              })}
            </ul>
          ) : (
            <p className="text-sm text-suave">Sem graduações registradas.</p>
          )}
        </section>

        <section className="flex flex-col gap-3 border-t-2 border-tinta pt-4">
          <h2 className="font-titulo text-xl font-bold">Contatos de emergência</h2>
          {contatos && contatos.length > 0 ? (
            <ol className="flex flex-col gap-3">
              {contatos.map((c) => (
                <li key={c.id} className="flex flex-col">
                  <span className="font-semibold">
                    {c.prioridade}. {c.nome}
                    {c.parentesco ? ` (${c.parentesco})` : ""}
                    {c.responsavel_legal && <span className="ml-2 text-xs font-semibold text-vermelho">RESPONSÁVEL LEGAL</span>}
                  </span>
                  <a href={`tel:${c.telefone}`} className="text-texto hover:text-vermelho">{c.telefone}</a>
                  {c.email && <span className="text-sm text-suave">{c.email}</span>}
                </li>
              ))}
            </ol>
          ) : (
            <p className="text-sm text-suave">Nenhum contato cadastrado.</p>
          )}
        </section>

        <section className="flex flex-col gap-3 border-t-2 border-tinta pt-4">
          <h2 className="font-titulo text-xl font-bold">Ficha de saúde</h2>
          {saude ? (
            <dl className="grid grid-cols-[auto_1fr] gap-x-4 gap-y-2 text-sm">
              <dt className="text-suave">Plano de saúde</dt><dd>{saude.plano_saude ?? "—"} {saude.numero_carteirinha ? `· nº ${saude.numero_carteirinha}` : ""}</dd>
              <dt className="text-suave">Hospital</dt><dd>{saude.hospital_referencia ?? "—"}</dd>
              <dt className="text-suave">Tipo sanguíneo</dt><dd>{saude.tipo_sanguineo ?? "—"}</dd>
              <dt className="text-suave">Alergias</dt><dd>{saude.alergias ?? "—"}</dd>
              <dt className="text-suave">Condições</dt><dd>{saude.condicoes_medicas ?? "—"}</dd>
              <dt className="text-suave">Medicamentos</dt><dd>{saude.medicamentos ?? "—"}</dd>
              <dt className="text-suave">Consentimento</dt><dd>{formatarData(String(saude.consentimento_em).slice(0, 10))}</dd>
            </dl>
          ) : (
            <p className="text-sm text-texto">
              Ainda não preenchida. Por ser dado de saúde, só o próprio aluno ou o responsável pode preencher e autorizar,
              pelo app da Budora.
            </p>
          )}
        </section>
      </div>
    </>
  );
}
