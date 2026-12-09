# 5. Plan semanal y colaboración · TomaYa

Cada semana mostramos en clase un avance que se puede probar. Ajusten las fechas a las que indique el docente.

## 5.1 Avances por semana

| Semana | Incremento | Qué mostramos en clase | Ramas / responsables |
| --- | --- | --- | --- |
| 1 | Base de la app | Repositorio, README, proyecto que compila, tema y navegación Hoy / Medicamentos / Historial | `feature/tema-navegacion` · Interfaz |
| 2 | Persistencia + cuentas | Supabase con `schema.sql`, registro e inicio de sesión, alta y lista de medicamentos | `feature/auth`, `feature/medicamentos` · BD + Lógica |
| 3 | Seguridad + foto | RLS probado con 2 cuentas, foto de la caja en bucket privado, validaciones | `feature/rls`, `feature/foto` · BD + Interfaz |
| 4 | Función móvil distintiva | Notificación a la hora con *Tomado* / *Posponer*; agenda de Hoy | `feature/notificaciones`, `feature/hoy` · Lógica |
| 5 | Integración y pulido | Existencias, historial, estados de carga, vacío, error y sin conexión | `feature/historial` · Lógica + Interfaz |
| 6 | Versión candidata | Matriz de pruebas llena, APK firmado instalado, presentación ensayada | `release/1.0` · Todos |

## 5.2 Reparto (todos programan)

| Integrante | Implementa | Explica en la exposición |
| --- | --- | --- |
| _(nombre)_ — Líder / documentación | `login_screen.dart`, `auth_service.dart`, docs | Problema, usuario y autenticación |
| _(nombre)_ — Interfaz | `app_theme.dart`, `hoy_screen.dart`, `medicamentos_screen.dart`, `widgets/` | Identidad visual y experiencia móvil |
| _(nombre)_ — Lógica | `notification_service.dart`, `toma_service.dart`, `historial_screen.dart` | Recordatorios (la función móvil) |
| _(nombre)_ — Datos / pruebas | `schema.sql`, `medicamento_service.dart`, `medicamento_form_screen.dart`, `test/` | RLS, fotos y pruebas |

## 5.3 Reglas de GitHub

1. `main` siempre compila. Nadie sube directo a `main`.
2. Una rama por función: `feature/<nombre>`.
3. Commits pequeños en español: `feat: agrega aviso de existencias`, `fix: evita toma duplicada`.
4. Pull Request con descripción y captura; **otro integrante** lo revisa y prueba antes del merge.
5. Nunca subir `env.json`, `key.properties` ni `.jks`.

## 5.4 Bitácora de acuerdos

| Fecha | Acuerdo / tarea | Responsable | Estado |
| --- | --- | --- | --- |
| | Crear repositorio y dar acceso al docente | | |
| | Crear proyecto Supabase y ejecutar `schema.sql` | | |
| | | | |
