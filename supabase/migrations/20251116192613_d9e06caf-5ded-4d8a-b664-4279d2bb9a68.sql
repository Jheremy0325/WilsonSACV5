-- Create app_role enum
CREATE TYPE public.app_role AS ENUM ('admin', 'user');

-- Create profiles table
CREATE TABLE public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL,
  email TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Create user_roles table
CREATE TABLE public.user_roles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  role app_role NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(user_id, role)
);

-- Create categories table
CREATE TABLE public.categories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL UNIQUE,
  description TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Create suppliers table
CREATE TABLE public.suppliers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  contact_name TEXT,
  email TEXT,
  phone TEXT,
  address TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Create products table (inventory)
CREATE TABLE public.products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  description TEXT,
  category_id UUID REFERENCES public.categories(id) ON DELETE SET NULL,
  supplier_id UUID REFERENCES public.suppliers(id) ON DELETE SET NULL,
  sku TEXT UNIQUE NOT NULL,
  price DECIMAL(10, 2) NOT NULL,
  stock INTEGER NOT NULL DEFAULT 0,
  min_stock INTEGER NOT NULL DEFAULT 10,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Enable Row Level Security
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.suppliers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;

-- Create security definer function to check roles
CREATE OR REPLACE FUNCTION public.has_role(_user_id UUID, _role app_role)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_roles
    WHERE user_id = _user_id AND role = _role
  )
$$;

-- RLS Policies for profiles
CREATE POLICY "Users can view all profiles" ON public.profiles
  FOR SELECT USING (true);

CREATE POLICY "Users can update own profile" ON public.profiles
  FOR UPDATE USING (auth.uid() = id);

CREATE POLICY "Admins can insert profiles" ON public.profiles
  FOR INSERT WITH CHECK (public.has_role(auth.uid(), 'admin'));

-- RLS Policies for user_roles
CREATE POLICY "Admins can view all roles" ON public.user_roles
  FOR SELECT USING (public.has_role(auth.uid(), 'admin'));

CREATE POLICY "Admins can insert roles" ON public.user_roles
  FOR INSERT WITH CHECK (public.has_role(auth.uid(), 'admin'));

CREATE POLICY "Admins can delete roles" ON public.user_roles
  FOR DELETE USING (public.has_role(auth.uid(), 'admin'));

-- RLS Policies for categories
CREATE POLICY "Anyone can view categories" ON public.categories
  FOR SELECT USING (true);

CREATE POLICY "Admins can insert categories" ON public.categories
  FOR INSERT WITH CHECK (public.has_role(auth.uid(), 'admin'));

CREATE POLICY "Admins can update categories" ON public.categories
  FOR UPDATE USING (public.has_role(auth.uid(), 'admin'));

CREATE POLICY "Admins can delete categories" ON public.categories
  FOR DELETE USING (public.has_role(auth.uid(), 'admin'));

-- RLS Policies for suppliers
CREATE POLICY "Anyone can view suppliers" ON public.suppliers
  FOR SELECT USING (true);

CREATE POLICY "Authenticated users can insert suppliers" ON public.suppliers
  FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);

CREATE POLICY "Authenticated users can update suppliers" ON public.suppliers
  FOR UPDATE USING (auth.uid() IS NOT NULL);

CREATE POLICY "Admins can delete suppliers" ON public.suppliers
  FOR DELETE USING (public.has_role(auth.uid(), 'admin'));

-- RLS Policies for products
CREATE POLICY "Anyone can view products" ON public.products
  FOR SELECT USING (true);

CREATE POLICY "Authenticated users can insert products" ON public.products
  FOR INSERT WITH CHECK (auth.uid() IS NOT NULL);

CREATE POLICY "Authenticated users can update products" ON public.products
  FOR UPDATE USING (auth.uid() IS NOT NULL);

CREATE POLICY "Admins can delete products" ON public.products
  FOR DELETE USING (public.has_role(auth.uid(), 'admin'));

-- Create function to handle new user registration
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, email)
  VALUES (
    NEW.id,
    COALESCE(NEW.raw_user_meta_data->>'full_name', 'Usuario'),
    NEW.email
  );
  RETURN NEW;
END;
$$;

-- Trigger for new user creation
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Create update timestamp function
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

-- Triggers for updated_at
CREATE TRIGGER update_profiles_updated_at BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_suppliers_updated_at BEFORE UPDATE ON public.suppliers
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_products_updated_at BEFORE UPDATE ON public.products
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- Insert sample categories
INSERT INTO public.categories (name, description) VALUES
  ('Procesadores', 'CPUs Intel y AMD'),
  ('Tarjetas Gráficas', 'GPUs NVIDIA y AMD'),
  ('Memoria RAM', 'Módulos de memoria DDR4 y DDR5'),
  ('Almacenamiento', 'SSDs y HDDs'),
  ('Placas Madre', 'Motherboards Intel y AMD'),
  ('Fuentes de Poder', 'PSUs certificadas'),
  ('Gabinetes', 'Cases ATX y Mini-ITX'),
  ('Periféricos', 'Teclados, mouse, auriculares'),
  ('Monitores', 'Pantallas LCD y LED');

-- Insert sample suppliers
INSERT INTO public.suppliers (name, contact_name, email, phone, address) VALUES
  ('TechDistribuidora SA', 'Juan Pérez', 'ventas@techdist.com', '+51 999 888 777', 'Av. Tecnología 123, Lima'),
  ('ComponentesPro SAC', 'María García', 'contacto@componentespro.com', '+51 988 777 666', 'Jr. Innovación 456, Miraflores'),
  ('GlobalPC Importaciones', 'Carlos Rodríguez', 'info@globalpc.pe', '+51 977 666 555', 'Av. Principal 789, San Isidro');

-- Insert sample products
INSERT INTO public.products (name, description, category_id, supplier_id, sku, price, stock, min_stock) VALUES
  ('Intel Core i9-13900K', 'Procesador Intel Core i9 13va Gen, 24 núcleos', (SELECT id FROM categories WHERE name = 'Procesadores'), (SELECT id FROM suppliers WHERE name = 'TechDistribuidora SA'), 'CPU-INTEL-13900K', 2599.00, 15, 5),
  ('AMD Ryzen 9 7950X', 'Procesador AMD Ryzen 9, 16 núcleos', (SELECT id FROM categories WHERE name = 'Procesadores'), (SELECT id FROM suppliers WHERE name = 'TechDistribuidora SA'), 'CPU-AMD-7950X', 2799.00, 12, 5),
  ('NVIDIA RTX 4090', 'Tarjeta Gráfica NVIDIA GeForce RTX 4090 24GB', (SELECT id FROM categories WHERE name = 'Tarjetas Gráficas'), (SELECT id FROM suppliers WHERE name = 'GlobalPC Importaciones'), 'GPU-RTX-4090', 7999.00, 8, 3),
  ('NVIDIA RTX 4070 Ti', 'Tarjeta Gráfica NVIDIA GeForce RTX 4070 Ti 12GB', (SELECT id FROM categories WHERE name = 'Tarjetas Gráficas'), (SELECT id FROM suppliers WHERE name = 'GlobalPC Importaciones'), 'GPU-RTX-4070TI', 3999.00, 20, 8),
  ('Corsair Vengeance 32GB DDR5', 'Kit Memoria RAM 32GB (2x16GB) DDR5 6000MHz', (SELECT id FROM categories WHERE name = 'Memoria RAM'), (SELECT id FROM suppliers WHERE name = 'ComponentesPro SAC'), 'RAM-CORS-32GB-DDR5', 899.00, 35, 15),
  ('Kingston Fury 16GB DDR4', 'Kit Memoria RAM 16GB (2x8GB) DDR4 3600MHz', (SELECT id FROM categories WHERE name = 'Memoria RAM'), (SELECT id FROM suppliers WHERE name = 'ComponentesPro SAC'), 'RAM-KING-16GB-DDR4', 349.00, 50, 20),
  ('Samsung 990 PRO 2TB', 'SSD NVMe M.2 2TB PCIe 4.0', (SELECT id FROM categories WHERE name = 'Almacenamiento'), (SELECT id FROM suppliers WHERE name = 'TechDistribuidora SA'), 'SSD-SAMS-990PRO-2TB', 899.00, 25, 10),
  ('WD Black 4TB HDD', 'Disco Duro 4TB 7200RPM SATA', (SELECT id FROM categories WHERE name = 'Almacenamiento'), (SELECT id FROM suppliers WHERE name = 'ComponentesPro SAC'), 'HDD-WD-BLACK-4TB', 399.00, 30, 12),
  ('ASUS ROG Strix Z790', 'Placa Madre ATX Intel Z790 DDR5', (SELECT id FROM categories WHERE name = 'Placas Madre'), (SELECT id FROM suppliers WHERE name = 'GlobalPC Importaciones'), 'MB-ASUS-Z790', 1899.00, 10, 5),
  ('MSI MPG B650 Gaming', 'Placa Madre ATX AMD B650 DDR5', (SELECT id FROM categories WHERE name = 'Placas Madre'), (SELECT id FROM suppliers WHERE name = 'GlobalPC Importaciones'), 'MB-MSI-B650', 999.00, 18, 8),
  ('Corsair RM1000x', 'Fuente de Poder 1000W 80+ Gold Modular', (SELECT id FROM categories WHERE name = 'Fuentes de Poder'), (SELECT id FROM suppliers WHERE name = 'ComponentesPro SAC'), 'PSU-CORS-1000W', 799.00, 22, 10),
  ('NZXT H510 Elite', 'Gabinete ATX Vidrio Templado RGB', (SELECT id FROM categories WHERE name = 'Gabinetes'), (SELECT id FROM suppliers WHERE name = 'ComponentesPro SAC'), 'CASE-NZXT-H510', 599.00, 15, 8),
  ('Logitech G Pro X', 'Teclado Mecánico RGB Gaming', (SELECT id FROM categories WHERE name = 'Periféricos'), (SELECT id FROM suppliers WHERE name = 'TechDistribuidora SA'), 'KB-LOGI-GPROX', 499.00, 40, 15),
  ('Razer DeathAdder V3', 'Mouse Gaming RGB 30000 DPI', (SELECT id FROM categories WHERE name = 'Periféricos'), (SELECT id FROM suppliers WHERE name = 'TechDistribuidora SA'), 'MOUSE-RAZER-DAV3', 299.00, 55, 20),
  ('LG UltraGear 27" 4K', 'Monitor Gaming 27" 4K 144Hz IPS', (SELECT id FROM categories WHERE name = 'Monitores'), (SELECT id FROM suppliers WHERE name = 'GlobalPC Importaciones'), 'MON-LG-27-4K', 2499.00, 12, 5);