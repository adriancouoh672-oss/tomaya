# 1. Propuesta · TomaYa

> Versión actualizada de la propuesta entregada. Cambio respecto a la versión inicial: los datos se guardan en **Supabase** (con cuentas y RLS) en lugar de solo en el teléfono, como piden los lineamientos del proyecto final. Los recordatorios siguen siendo locales, por eso funcionan sin internet.

| Campo | Información |
| --- | --- |
| Nombre del proyecto | TomaYa |
| Equipo | Rosado Couoh Adrian Fernando (proyecto individual autorizado por el docente): análisis, interfaz, lógica, base de datos, pruebas y documentación |
| Modalidad | A: proyecto nuevo |
| Problema | Personas con tratamientos olvidan tomas o no recuerdan si ya las tomaron, sobre todo con varios medicamentos y horarios. Hoy usan alarmas genéricas sin nombre ni dosis, notas en papel o pastilleros; nada avisa cuando se acaba la caja ni deja historial para el médico. |
| Usuario objetivo | Persona de 15 a 75 años con al menos un tratamiento (crónico o temporal) que siempre trae su teléfono; también familiares que cuidan a alguien. Usa la app al recibir la receta, a la hora de cada toma y en la consulta médica. |
| Solución propuesta | App que registra cada medicamento (dosis, horas, existencias, foto de la caja), avisa a la hora exacta, confirma la toma con un toque y muestra el cumplimiento. Beneficio: menos tomas olvidadas o duplicadas y un historial real del tratamiento. |
| Funciones prioritarias | 1) Registrar medicamento con foto · 2) Recordatorio con notificación · 3) Registro de tomas · 4) Agenda del día · 5) Aviso de existencias · 6) Historial de cumplimiento |
| Datos y seguridad | Supabase guarda medicamentos, tomas y fotos. Cada usuario solo ve lo suyo (RLS en tablas y en el bucket privado). Permisos del teléfono: notificaciones, alarmas exactas, cámara (opcional). No se piden nombre real, ubicación ni contactos. |
| Diferenciación móvil | Aviso a la hora exacta donde esté el usuario, aun sin internet y con la app cerrada; confirmar desde la notificación; foto de la caja con la cámara. |
| Alcance y riesgos | Entrega: APK Android con las 6 funciones. No entrega: web, iOS, cuidadores, lectura de recetas, consejos médicos. Riesgos: ahorro de batería que retrasa avisos, permisos negados, poca experiencia en móvil, pérdida de conexión al registrar. |

## Pregunta de validación

**Si quitáramos la app y dejáramos solo un sistema web, ¿qué perdería el usuario?** El aviso en el momento de la toma, que es la función central: una página web solo sirve si el usuario la abre. También perdería la confirmación con un toque desde la notificación y la foto rápida de la caja.
