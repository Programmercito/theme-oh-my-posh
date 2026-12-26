# Devcito Terminal Theme 🚀

Un tema personalizado para **Oh My Posh** con un script de bienvenida tipo "Dashboard" para PowerShell.

![Preview](picture.png) ![PowerShell](https://img.shields.io/badge/Shell-PowerShell-5391FE?logo=powershell&logoColor=white)

## 📂 Archivos

El proyecto consta de dos archivos principales que deben estar en tu carpeta de temas (por ejemplo: `~/codes/theme/`):

1.  **`devcito.omp.json`**: Configuración del tema (Prompt minimalista, info flotante, Git, versiones).
2.  **`welcome.ps1`**: Script de inicio con resumen del sistema y noticias tech.

## 🛠️ Instalación y Configuración

### 1. Requisitos Previos
*   **Oh My Posh** debe estar instalado.
*   Una **Nerd Font** instalada y configurada en tu terminal (recomendada: *JetBrainsMono Nerd Font* o *MesloLGS NF*) para ver los iconos correctamente.

### 2. Configurar el Perfil de PowerShell

Para activar el tema y el mensaje de bienvenida, necesitas editar tu perfil de PowerShell.

1.  Abre o crea tu perfil ejecutando en la terminal:
    ```powershell 
    code $PROFILE
    ```

2.  Agrega el siguiente bloque de código. Asegúrate de ajustar las rutas si guardaste los archivos en otro lugar.

    ```powershell
    # ---------------------------------------------------------
    # 🎨 Devcito Theme Configuration
    # ---------------------------------------------------------

    # 1. Iniciar Oh My Posh con el tema
    # Ajusta la ruta si es necesario
    oh-my-posh init pwsh --config "$env:USERPROFILE\codes\theme\devcito.omp.json" | Invoke-Expression

    # 2. Ejecutar Script de Bienvenida (Dashboard)
    # Se recomienda poner esto al FINAL del archivo
    if (Test-Path "$HOME\codes\theme\welcome.ps1") {
        . "$HOME\codes\theme\welcome.ps1"
    }
    ```

3.  Guarda el archivo y reinicia tu terminal (o ejecuta `. $PROFILE` para recargar).

Al iniciar una sesión verás una cabecera textual `DEVCITO TERMINAL` en modo desarrollador, dentro de un marco TUI redondeado, y un dashboard con:

* Estado visual de la sesión y hora actual.
* Usuario, equipo y consumo de RAM.
* Clima actual, saludo, fecha y hora de la ubicación configurada.
* Versiones detectadas de Node, Java, PHP, Go y Rust.
* Una noticia tecnológica aleatoria almacenada en caché para no ralentizar cada inicio.

## 🎨 Personalización

### Script de Bienvenida (`welcome.ps1`)
Puedes editar este archivo para cambiar:
*   **Noticias**: Cambia la URL de la API en `Invoke-RestMethod` si prefieres noticias de otra categoría o fuente.
*   **Colores**: Puedes ajustar los colores de `Write-Host` y los caracteres de borde definidos al inicio del script.
*   **Versiones**: Agrega o quita herramientas en las variables de versiones, el objeto de caché y la lista `$toolItems`.
*   **Clima**: Cambia `$WeatherConfig.City`, `Latitude`, `Longitude` y `Units` al inicio de `welcome.ps1`. `Units` acepta `celsius` o `fahrenheit`; los datos se obtienen de Open-Meteo.
*   **Diseño**: El panel se adapta al ancho de la terminal y muestra las herramientas en una o dos columnas.

### Tema (`devcito.omp.json`)
*   Cambia los colores hexadecimales en `"segments"` para ajustar el estilo visual del prompt.
*   Modifica `"template"` para mostrar diferente información.

---
