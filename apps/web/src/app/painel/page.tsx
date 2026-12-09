import { redirect } from "next/navigation";
import { criarClienteServidor } from "@/lib/supabase/server";
import { Marca } from "@/components/ui";
import { FormNovaAcademia } from "./form-academia";

export default async function Painel() {
  const supabase = await criarClienteServidor();
  const { data: auth } = await supabase.auth.getUser();
  if (!auth.user) redirect("/entrar");

  // Graças à RLS, só voltam as academias em que este usuário é dono.
  const [{ data: perfil }, { data: vinculos }] = await Promise.all([
    supabase.from("perfis").select("nome").eq("id", auth.user.id).single(),
    supabase
      .from("membros")
      .select("academia_id, academias(nome)")
      .eq("perfil_id", auth.user.id)
      .eq("papel", "dono"),
  ]);

  const academia = vinculos?.[0];
  const primeiroNome = perfil?.nome?.split(" ")[0] ?? "";

  return (
    <div className="flex flex-1 flex-col">
      <header className="border-b border-tinta">
        <div className="mx-auto flex max-w-6xl items-center justify-between px-6 py-4">
          <Marca className="text-xl" />
          <form action="/sair" method="post">
            <button className="text-sm font-medium text-texto hover:text-tinta">Sair</button>
          </form>
        </div>
      </header>

      <main className="mx-auto flex w-full max-w-6xl flex-col gap-10 px-6 py-12">
        {academia ? (
          <>
            <div className="flex flex-col gap-2">
              <p className="text-sm text-suave">Olá, {primeiroNome}</p>
              <h1 className="font-titulo text-5xl font-bold tracking-tight">
                {(academia.academias as unknown as { nome: string } | null)?.nome}
              </h1>
            </div>
            <section className="grid gap-x-10 gap-y-8 sm:grid-cols-2 lg:grid-cols-4">
              {["Alunos", "Turmas", "Graduações", "Financeiro"].map((item, i) => (
                <div key={item} className="flex flex-col gap-2 border-t-2 border-tinta pt-4">
                  <span className="font-titulo font-semibold text-vermelho">0{i + 1}</span>
                  <h2 className="text-lg font-semibold">{item}</h2>
                  <p className="text-sm text-suave">Em construção</p>
                </div>
              ))}
            </section>
          </>
        ) : (
          <>
            <div className="flex flex-col gap-3">
              <p className="text-sm text-suave">Bem-vindo, {primeiroNome}</p>
              <h1 className="font-titulo text-5xl font-bold tracking-tight">Vamos criar sua academia</h1>
              <p className="max-w-xl text-texto">
                Você será o dono. Depois poderá convidar professores e cadastrar alunos.
              </p>
            </div>
            <FormNovaAcademia />
          </>
        )}
      </main>
    </div>
  );
}
