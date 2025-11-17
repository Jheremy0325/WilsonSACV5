import { useEffect } from "react";
import { useNavigate } from "react-router-dom";
import { supabase } from "@/integrations/supabase/client";
import { Button } from "@/components/ui/button";

const Index = () => {
  const navigate = useNavigate();

  useEffect(() => {
    supabase.auth.getSession().then(({ data: { session } }) => {
      if (session) {
        navigate("/dashboard");
      }
    });
  }, [navigate]);

  return (
    <div className="flex min-h-screen items-center justify-center bg-gradient-to-br from-primary/10 to-accent/10">
      <div className="text-center space-y-6 p-8">
        <h1 className="text-5xl font-bold text-foreground">WILSON SAC</h1>
        <p className="text-xl text-muted-foreground">
          Sistema de Gestión de Inventario
        </p>
        <p className="text-lg text-muted-foreground">
          Venta de Computadoras y Componentes de PC
        </p>
        <Button size="lg" onClick={() => navigate("/auth")}>
          Ingresar al Sistema
        </Button>
      </div>
    </div>
  );
};

export default Index;
