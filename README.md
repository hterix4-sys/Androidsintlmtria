# LD9 Lite

Herramienta comunitaria para diagnosticar y optimizar instalaciones oficiales de LDPlayer 9 en Windows.

## Objetivos
- Reducir consumo innecesario del equipo anfitrión.
- Facilitar configuraciones consistentes para varias instancias.
- Perfil inicial objetivo por instancia: **2 núcleos de CPU y 3 GB de RAM**.
- Mantener intactos el motor Android, Google Play, ADB y los componentes necesarios.
- No redistribuir ni modificar binarios propietarios de LDPlayer.

## Estado
**Fase inicial:** estructura del proyecto y diagnóstico de solo lectura. Las optimizaciones se añadirán gradualmente, con vista previa, registro de cambios y restauración cuando corresponda.

## Uso
1. Descarga el repositorio.
2. Abre PowerShell.
3. Ejecuta:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\src\LD9Lite.ps1
```
El diagnóstico no cambia la configuración del sistema.

## Seguridad
LD9 Lite no desinstala componentes ni desactiva servicios de Windows indiscriminadamente. Cada cambio futuro identificará qué modifica y permitirá revisarlo antes de aplicarlo.

## Requisitos
- Windows 10 u 11 de 64 bits.
- PowerShell 5.1 o posterior.
- Instalación oficial de LDPlayer 9 para funciones específicas del emulador.

## Aviso
Proyecto independiente y no afiliado a LDPlayer. LDPlayer es propiedad de sus respectivos titulares.
