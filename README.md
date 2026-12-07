# MiControl TDC (VES · USD)

Aplicación web progresiva (**PWA**) 100% local para controlar tus tarjetas de crédito en **Bolívares (VES)** y **Dólares (USD)**, escrita en español venezolano y sin dependencias externas que instalar.

## Funcionalidades principales

- **Gestión de Tarjetas**: Registra banco, alias, últimos 4 dígitos, red, vencimiento (`MM/AA`), moneda base (`VES` o `USD`), límite de crédito y plazo sin intereses editable (**30 días por defecto**).
- **Escaneo OCR con Gemini Vision**: Toma foto con la cámara del celular o sube una imagen de la factura para extraer automáticamente comercio, fecha, monto, moneda y categoría sugerida (todo editable antes de guardar).
- **Multimoneda dentro de la misma tarjeta**: Registra consumos en USD en tarjetas en VES (o viceversa) usando la tasa referencial en **Bs. por 1 USD** obtenida directamente desde el **Banco Central de Venezuela (`https://www.bcv.org.ve/`)** a través del servidor local, y totalmente **editable** en cualquier momento.
- **Carpeta Local de Facturas**: Conserva cada factura optimizada en **IndexedDB**, organizada virtualmente por `Tarjeta / Mes`, con visor con zoom y descarga individual.
- **Semáforo de Alertas (30 días editable)**: Avisa en rojo (vencido), ámbar (próximo a vencer) y verde (al día) para evitar cargos por intereses.
- **Abonos (FIFO o Manual)**: Registra abonos que disminuyen la deuda y liberan crédito disponible, cubriendo automáticamente los consumos más antiguos (**FIFO**) o los consumos específicos que selecciones.
- **Estado de Cuenta (Log)**: Filtra por **mes específico** o **entre 2 fechas**, por tarjeta, categoría, tipo o estado, y exporta a **CSV** para Excel.
- **Respaldo completo**: Exporta e importa todo (tarjetas, consumos, abonos e imágenes de facturas) en un archivo `.json`.

## Cómo abrirla en tu PC (Windows)

1. Haz doble clic en **`iniciar-app.bat`** (usa el servidor integrado de Windows PowerShell, no requiere instalar Node ni Python).
2. Se abrirá automáticamente en `http://localhost:8080/` donde puedes instalarla como app desde el ícono de instalación de Chrome/Edge.

## Cómo usarla en tu celular (como PWA instalable)

Como es una app 100% estática en el navegador:
- Puedes subir esta carpeta gratis a **Netlify Drop**, **Cloudflare Pages** o **GitHub Pages** (HTTPS).
- Luego ábrela desde Chrome (Android) o Safari (iOS) y selecciona **"Agregar a pantalla de inicio"**.
- Tus datos, facturas y API Key de Gemini nunca salen de tu teléfono (salvo la imagen enviada directo a Google Gemini cuando escaneas con OCR).

## Configurar el OCR con Gemini

1. Obtén una API Key gratuita en [Google AI Studio](https://aistudio.google.com/apikey).
2. En la app, entra a **Ajustes**, pega tu API Key y pulsa **Probar** y luego **Guardar Ajustes**.
