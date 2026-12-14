# MesaPyme · Entorno integrado

El portal Next.js usa el flujo de código de autorización de Microsoft Entra ID con PKCE y una cookie de sesión firmada. Los servicios validan una clave interna y reciben el identificador del usuario desde el portal. El rol se consulta en MP_SOL.USUARIO. Solo el servidor web se publica en localhost:8090. Las API requieren una red Docker privada y el acceso externo requiere un proxy HTTPS.

## Preparación

1. Desde Database Actions con ADMIN, ejecutar diagnostico.sql. Revisar los nombres de las tablas y las cuentas. Si un esquema ya contiene tablas, revisar diferencias antes de instalar. Los scripts originales de cada repositorio usan SQLcl o SQL*Plus, requieren el propietario correspondiente y se aplican una sola vez en un esquema vacío.
2. En MP_SOL, vincular cada identidad de Microsoft Entra ID con su oidc_sub exacto, nombre, rol y activo=1. Usar SOLICITANTE, TECNICO y ADMINISTRADOR. Los valores demo|... son datos de ejemplo. Desactivar los técnicos ficticios antes de asignar solicitudes reales.
3. Registrar una aplicación web compatible con Azure AD B2C y configurar APP_URL/api/mesa/callback como URI de redirección web. APP_URL es el origen HTTPS sin barra final. Configurar B2C_TENANT (el nombre del tenant, sin .onmicrosoft.com), B2C_POLICY, ENTRA_CLIENT_ID y ENTRA_CLIENT_SECRET en el servidor. La sesión valida el ID token, emisor, audiencia, firma, vencimiento, política y nonce. La aplicación MesaPyme registrada inicialmente indicaba que solo admite Entra ID; se debe verificar su compatibilidad con B2C antes de usarla.
4. En mesapyme-infra, copiar .env.example a .env con permisos 600. Completar los valores en el servidor. Generar INTERNAL_KEY y SESSION_KEY por separado con openssl rand -hex 32. No incluir secretos en Git ni en la entrega.
5. Configurar ORACLE_URL con el descriptor JDBC de la base. Para mTLS, extraer el wallet en wallet/ con acceso de lectura para el usuario 10001 de los contenedores. Usar el alias real y TNS_ADMIN=/wallet. Verificar que las rutas de sqlnet.ora correspondan al montaje. Para TLS usar el descriptor TCPS provisto por Oracle.
6. Con las cinco carpetas hermanas, ejecutar desde mesapyme-infra los comandos siguientes.

```bash
sudo docker compose -f compose.oracle.yaml config --quiet
sudo docker compose -f compose.oracle.yaml up -d --build
sudo docker compose -f compose.oracle.yaml ps
curl --retry 8 --retry-connrefused --retry-delay 3 -I http://127.0.0.1:8090/
```

El puerto 80 de la demostración permanece libre de cambios. Configurar la ruta HTTPS al puerto 8090 antes de probar Microsoft Entra ID. Confirmar que el proxy conserva Origin. Verificar las tres cuentas en navegadores separados y contrastar la solicitud, su historial y sus alertas con Oracle. Un HTTP 200 de la portada por sí solo no acredita la integración.

## Pruebas locales

En cada repositorio Java ejecutar mvn test. H2 se inicializa solo en el perfil de desarrollo. El perfil oracle deshabilita la inicialización automática. El publicador de eventos usa ese perfil y reintenta fallas a los 30 segundos. Para el portal ejecutar npm test y NEXT_PUBLIC_MESA_MODE=oracle npm run build. La demostración local se obtiene al compilar sin esa variable.
