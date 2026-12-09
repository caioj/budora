import { redirect } from "next/navigation";

// Por enquanto a raiz leva direto ao painel (o proxy manda para o login se preciso).
// O site de vendas entra aqui mais adiante.
export default function Inicio() {
  redirect("/painel");
}
