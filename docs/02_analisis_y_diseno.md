# 2. Análisis y diseño · TomaYa

## 2.1 Investigación

| Fuente | Qué hicimos | Hallazgo |
| --- | --- | --- |
| Entrevista 1 _(nombre/relación, fecha)_ | Persona con tratamiento crónico | _(llenar: cómo recuerda hoy sus tomas, qué falla)_ |
| Entrevista 2 _(nombre/relación, fecha)_ | Familiar que cuida a un adulto mayor | _(llenar)_ |
| Observación | Revisamos cómo usan alarmas del teléfono y pastilleros | Las alarmas no dicen qué medicamento ni dosis; no queda registro |

> Guía para la entrevista (5 min): ¿Cuántos medicamentos tomas y a qué horas? ¿Cómo te acuerdas hoy? ¿Te ha pasado no saber si ya tomaste uno? ¿Cómo sabes cuándo comprar más? ¿Tu médico te pregunta si cumples el tratamiento?

## 2.2 Roles

Un solo rol: **usuario** (paciente o cuidador). Cada cuenta ve únicamente sus propios datos.

## 2.3 Historias de usuario

| # | Historia | Criterio de aceptación |
| --- | --- | --- |
| HU1 | Como usuario, quiero crear una cuenta e iniciar sesión, para que mis datos estén protegidos. | Con correo y contraseña válidos entro a la app; con datos incorrectos veo "Correo o contraseña incorrectos" y no entro. |
| HU2 | Como usuario, quiero registrar un medicamento con dosis, horas y existencias, para que la app sepa cuándo avisarme. | Al guardar, el medicamento aparece en la lista y sus horas en la agenda de Hoy. Sin nombre o sin horas no se guarda y se muestra el error. |
| HU3 | Como usuario, quiero tomar una foto de la caja, para reconocer el medicamento correcto. | La foto queda asociada al medicamento y se ve al abrirlo; otra cuenta no puede verla. |
| HU4 | Como usuario, quiero recibir una notificación a la hora de la toma, para no olvidarla. | A la hora programada llega la notificación con nombre y dosis, aun con la app cerrada y sin internet. |
| HU5 | Como usuario, quiero confirmar la toma con un toque, para registrar que la tomé. | Al tocar *Tomado* (en la notificación o en Hoy) la toma queda guardada con hora y no se duplica. Sin internet se muestra error y no se confirma. |
| HU6 | Como usuario, quiero ver mis tomas de hoy, para saber qué me falta. | Hoy muestra cada toma como pendiente, tomada u omitida (60 min de tolerancia) y el progreso del día. |
| HU7 | Como usuario, quiero que me avise cuando se acaban las pastillas, para comprar a tiempo. | Cuando las existencias alcanzan para 3 días o menos aparece el aviso en Hoy y una notificación. |
| HU8 | Como usuario, quiero ver mi historial, para mostrarle al médico cómo voy. | Historial muestra % de cumplimiento de 7 o 30 días, por día y por medicamento. |

## 2.4 Requisitos

**Funcionales:** RF1 autenticación · RF2 CRUD de medicamentos · RF3 foto de la caja · RF4 recordatorios diarios por hora · RF5 posponer 10 min · RF6 registrar y deshacer toma · RF7 agenda del día · RF8 aviso de existencias · RF9 historial 7/30 días.

**No funcionales:**
- Seguridad: RLS en todas las tablas y en Storage; sin secretos en el APK ni en el repositorio.
- Usabilidad: textos de 16 px o más, botones de 48 px o más, flujo de confirmación en 1 toque.
- Estabilidad: errores de red controlados, sin confirmaciones falsas.
- Rendimiento: la agenda carga en menos de 2 s con conexión normal.

## 2.5 Mapa de navegación

```mermaid
flowchart TD
    A[Inicio de sesión / Registro] -->|sesión válida| B[Hoy]
    B <--> C[Medicamentos]
    B <--> D[Historial]
    C <--> D
    C -->|Agregar / tocar uno| E[Formulario de medicamento]
    E -->|Cámara / Galería| F[Foto de la caja]
    E -->|Guardar o eliminar| C
    N[Notificación] -->|Tomado / Posponer / tocar| B
    B -->|Menú > Cerrar sesión| A
```

## 2.6 Bocetos de pantallas esenciales

Ver `docs/bocetos/` (imágenes de las 4 pantallas principales).

| Pantalla | Contenido |
| --- | --- |
| Iniciar sesión | Logo, correo, contraseña, botón Entrar, enlace a registro |
| Hoy | Fecha, tarjeta de progreso (3 de 5 tomas), avisos de existencias, lista por hora con botón **Tomar** |
| Medicamentos | Tarjetas con nombre, dosis, horas y existencias; botón **Agregar** |
| Formulario | Foto, nombre, dosis, pastillas por toma, existencias, horas (chips), fechas, activo, notas, Guardar |
| Historial | Selector 7/30 días, % general, barras por día, % por medicamento |

## 2.7 Guía visual

| Elemento | Valor | Uso |
| --- | --- | --- |
| Primario | `#0F766E` verde azulado | Barra de progreso, íconos, marca |
| Acento | `#F97316` coral | Botón *Tomar*, *Agregar*, avisos de existencias |
| Fondo | `#F7F5F0` crema | Fondo general |
| Tomada / Pendiente / Omitida | `#16A34A` / `#F59E0B` / `#DC2626` | Estados de toma |
| Tipografía | Roboto (sistema); títulos 20–24 px, texto 16–17 px | Legible para adultos mayores |

## 2.8 Flujo que se demostrará

1. Registrarse con una cuenta nueva.
2. Agregar "Metformina 500 mg", 1 pastilla, 6 en existencia, horas = *dentro de 2 minutos* y 20:00, con foto.
3. Bloquear el teléfono y esperar la notificación → tocar **Tomado**.
4. Ver en Hoy la toma en verde y el aviso de existencias bajas.
5. Abrir Historial y mostrar el porcentaje.
6. Caso inválido: intentar guardar sin horas → mensaje de error.
7. Caso de seguridad: entrar con una segunda cuenta → no ve los datos de la primera.
8. Caso sin conexión: modo avión → tocar Tomar → mensaje "Sin conexión… No se guardó nada".
