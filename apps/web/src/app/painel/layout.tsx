import Link from "next/link";
import { Marca } from "@/components/ui";
import { obterSessaoDono } from "@/lib/academia";

export default async function LayoutPainel({ children }: LayoutProps<"/painel">) {
  const { academia } = await obterSessaoDono();

  return (
    <div className="flex flex-1 flex-col">
      <header className="border-b border-tinta">
        <div className="mx-auto flex max-w-6xl flex-wrap items-center justify-between gap-4 px-6 py-4">
          <div className="flex items-center gap-8">
            <Link href="/painel" aria-label="Início do painel">
              <Marca className="text-xl" />
            </Link>
            {academia && (
              <nav className="flex gap-6 text-sm font-medium">
                <Link href="/painel" className="hover:text-vermelho">Visão geral</Link>
                <Link href="/painel/alunos" className="hover:text-vermelho">Alunos</Link>
              </nav>
            )}
          </div>
          <form action="/sair" method="post">
            <button className="text-sm font-medium text-texto hover:text-tinta">Sair</button>
          </form>
        </div>
      </header>
      <main className="mx-auto flex w-full max-w-6xl flex-col gap-10 px-6 py-12">{children}</main>
    </div>
  );
}
