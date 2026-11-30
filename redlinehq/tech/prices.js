/*
 * ============================================================
 *  REDLINE TECHNOLOGIES: starting prices ("desde")
 *  Change any number or text here. No rebuild needed.
 *
 *  price: a number (shown as "desde $X"), 0 for "Gratis",
 *         or text like "$25" when it's a fixed price.
 *  card:  which service card the lowest price shows on
 *         (consulting | remote | pc | guide | web).
 *  launch: the "precio de lanzamiento" banner. on: true to show it.
 * ============================================================
 */
window.TECH_PRICES = {
  currency: "$",

  freeConsult: {
    es: "La primera consulta es gratis: hasta 15 minutos por WhatsApp o llamada para entender lo que necesitas y darte un precio. No incluye hacer el trabajo (reparaciones, configuraciones ni sesiones remotas).",
    en: "The first consultation is free: up to 15 minutes on WhatsApp or a call to understand what you need and give you a price. It doesn't include doing the work (repairs, setups or remote sessions).",
  },
  finePrint: {
    es: "Precios base. Te confirmo el precio final antes de empezar y nunca hago un trabajo sin que lo apruebes.",
    en: "Starting prices. I confirm the final price before starting, and I never do any work without your OK.",
  },

  launch: {
    on: false,
    text: {
      es: "Precio de lanzamiento: 15% de descuento para mis primeros 5 clientes a cambio de una reseña en Google.",
      en: "Launch price: 15% off for my first 5 clients in exchange for a Google review.",
    },
  },

  groups: [
    {
      name: { es: "Consultoría y soporte", en: "Consulting and support" },
      items: [
        { card: "consulting", name: { es: "Primera consulta", en: "First consultation" }, price: 0,
          note: { es: "WhatsApp o llamada, hasta 15 min. Para entender lo que necesitas y cotizar.", en: "WhatsApp or call, up to 15 min. To understand what you need and quote." } },
        { card: "remote", name: { es: "Asistencia remota de PC", en: "Remote PC support" }, price: 30,
          note: { es: "Primera hora. +$15 por cada media hora adicional. Si no lo resuelvo, no pagas.", en: "First hour. +$15 per extra half hour. If I can't fix it, you don't pay." } },
        { card: "consulting", name: { es: "Configuración en persona", en: "In-person setup" }, price: 45,
          note: { es: "Wi-Fi, impresora, computadora nueva. Cargo de viaje fuera del Área Metropolitana.", en: "Wi-Fi, printer, new computer. Travel fee outside the metro area." } },
        { card: "consulting", name: { es: "Asesoría de compra / lista de piezas", en: "Buying advice / parts list" }, price: "$25",
          note: { es: "Se acredita completo si después armo tu PC.", en: "Fully credited if I build your PC afterwards." } },
        { card: "consulting", name: { es: "Dominio y email profesional", en: "Domain and business email" }, price: 50,
          note: { es: "Más el costo del dominio.", en: "Plus the domain's cost." } },
      ],
    },
    {
      name: { es: "PCs", en: "PCs" },
      items: [
        { card: "pc", name: { es: "Upgrades (SSD, RAM, tarjeta gráfica)", en: "Upgrades (SSD, RAM, graphics card)" }, price: 40,
          note: { es: "Más piezas. Incluye pasar tu disco viejo al nuevo.", en: "Plus parts. Includes cloning your old drive." } },
        { card: "pc", name: { es: "Limpieza y pasta térmica", en: "Cleaning and thermal paste" }, price: 50,
          note: { es: "Laptop desde $65.", en: "Laptop from $65." } },
        { card: "pc", name: { es: "Formateo, Windows y drivers", en: "Format, Windows and drivers" }, price: 60,
          note: { es: "Respaldo de tus archivos: +$20.", en: "Backing up your files: +$20." } },
        { card: "guide", name: { es: "Guía para armar tu PC", en: "PC build guide" }, price: 60,
          note: { es: "Sesión de unas 2 horas, lista de piezas incluida.", en: "About a 2-hour session, parts list included." } },
        { card: "pc", name: { es: "PC a la medida (armado)", en: "Custom PC (assembly)" }, price: 100,
          note: { es: "Más piezas, que se pagan por adelantado. Enfriamiento líquido o RGB completo desde $150.", en: "Plus parts, paid up front. Liquid cooling or full RGB from $150." } },
      ],
    },
    {
      name: { es: "Páginas web", en: "Websites" },
      items: [
        { card: "web", name: { es: "Página sencilla (1 a 3 secciones, bilingüe)", en: "Simple site (1–3 sections, bilingual)" }, price: 300,
          note: { es: "50% al empezar.", en: "50% to start." } },
        { card: "web", name: { es: "Página de negocio con citas", en: "Business site with bookings" }, price: 800,
          note: { es: "Como esta: calendario, depósitos y WhatsApp. 50% al empezar.", en: "Like this one: calendar, deposits and WhatsApp. 50% to start." } },
        { card: "web", name: { es: "Mantenimiento", en: "Maintenance" }, price: 25, per: { es: "/mes", en: "/mo" },
          note: { es: "Cambios pequeños y soporte.", en: "Small changes and support." } },
      ],
    },
  ],
};
