import type { ComponentProps, ReactNode } from "react";

/** Logo da Budora: o "O" é um círculo cortado por uma faixa. */
export function Marca({ className = "" }: { className?: string }) {
  return (
    <span className={`font-titulo font-bold tracking-wide ${className}`}>
      BUD
      <svg
        viewBox="0 0 40 40"
        aria-hidden="true"
        className="inline-block h-[0.9em] w-[0.9em] align-[-0.1em] mx-[0.06em]"
      >
        <circle cx="20" cy="20" r="14" fill="none" stroke="#C8283A" strokeWidth="6" />
        <rect x="0" y="16" width="40" height="8" rx="2" fill="currentColor" />
        <rect x="26" y="16" width="3" height="8" fill="#F3F2EF" />
        <rect x="31" y="16" width="3" height="8" fill="#F3F2EF" />
      </svg>
      RA
    </span>
  );
}

/** Moldura das telas de login/cadastro. */
export function TelaAuth({ titulo, children }: { titulo: string; children: ReactNode }) {
  return (
    <main className="flex flex-1 items-center justify-center px-6 py-16">
      <div className="w-full max-w-sm flex flex-col gap-8">
        <Marca className="text-2xl" />
        <h1 className="font-titulo text-4xl font-bold leading-tight tracking-tight">{titulo}</h1>
        {children}
      </div>
    </main>
  );
}

export function Campo({
  rotulo,
  id,
  ...props
}: { rotulo: string; id: string } & ComponentProps<"input">) {
  return (
    <label htmlFor={id} className="flex flex-col gap-2 text-sm font-medium">
      {rotulo}
      <input
        id={id}
        name={id}
        className="h-12 rounded-md border border-tinta/30 bg-white px-3 text-base outline-none focus:border-tinta focus:ring-2 focus:ring-tinta/10"
        {...props}
      />
    </label>
  );
}

export function Botao({ children, ...props }: ComponentProps<"button">) {
  return (
    <button
      className="h-12 rounded-md bg-tinta px-4 font-semibold text-papel transition hover:bg-black disabled:opacity-60"
      {...props}
    >
      {children}
    </button>
  );
}

export function Erro({ mensagem }: { mensagem?: string | null }) {
  if (!mensagem) return null;
  return (
    <p role="alert" className="rounded-md border border-vermelho/40 bg-vermelho/5 px-3 py-2 text-sm text-vermelho-escuro">
      {mensagem}
    </p>
  );
}
