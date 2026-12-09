import Link from "next/link";
import { exigirAcademia } from "@/lib/academia";
import { FormAluno } from "./form-aluno";

export default async function NovoAluno() {
  const { supabase, academia } = await exigirAcademia();
  const [{ data: modalidades }, { data: niveis }] = await Promise.all([
    supabase.from("modalidades").select("id, nome, gradua").eq("academia_id", academia.id).order("nome"),
    supabase
      .from("niveis_graduacao")
      .select("id, modalidade_id, nome, infantil, ordem, max_graus")
      .eq("academia_id", academia.id)
      .order("infantil", { ascending: false })
      .order("ordem"),
  ]);

  return (
    <>
      <div className="flex flex-col gap-2">
        <Link href="/painel/alunos" className="text-sm text-suave hover:text-tinta">← Alunos</Link>
        <h1 className="font-titulo text-5xl font-bold tracking-tight">Cadastrar aluno</h1>
      </div>
      {modalidades?.length ? (
        <FormAluno modalidades={modalidades} niveis={niveis ?? []} />
      ) : (
        <p className="text-texto">
          Cadastre uma modalidade antes. <Link href="/painel" className="font-semibold text-vermelho">Voltar ao painel</Link>
        </p>
      )}
    </>
  );
}
