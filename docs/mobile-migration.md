# DreamTeam en el celular

La primera versión debe permitir que dos personas registren gastos desde sus teléfonos y vean el mismo saldo por moneda. La app actual de Streamlit seguirá funcionando durante las pruebas.

## Criterios para la primera versión

- Cada persona entra con su propia cuenta. Solo los miembros del hogar pueden consultar o modificar sus datos.
- Un gasto registra fecha, categoría, importe, moneda y quién pagó. Ambos miembros ven el cambio sin duplicar el gasto.
- Los saldos se calculan por moneda. Si una persona paga 100 y se divide en partes iguales, la otra debe 50. Si la segunda paga luego 40 en esa moneda, la deuda baja a 30.
- Probar con un segundo hogar independiente y comprobar que no pueda consultar ni editar los gastos del primero, incluso mediante la API.

## Transición propuesta

1. Probar la aplicación web instalable con datos ficticios y una vista previa en Vercel.
2. Validar una importación de prueba desde una copia de la hoja. Comparar cantidad de movimientos, totales y saldos por moneda con Streamlit.
3. Antes de cambiar de sistema, acordar el último registro en la hoja, respaldarla e importar los movimientos pendientes una sola vez.

Mantener credenciales y exportaciones de gastos fuera del repositorio. Después de validar los gastos, incorporar tareas compartidas, turnos y lista de supermercado.
