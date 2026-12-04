# Skills instaladas

283 skills de Claude Code instaladas como skills de proyecto en `.claude/skills/<nombre>/SKILL.md`.
Claude Code las carga solo en las sesiones abiertas sobre este repositorio. Para usar una a mano, escribe `/<nombre>` (por ejemplo `/copywriting`). Claude también puede elegirlas por su cuenta según la descripción de cada una.

| Origen | Commit | Skills | Nombres |
| --- | --- | --- | --- |
| [coreyhaines31/marketingskills](https://github.com/coreyhaines31/marketingskills) | `68882ca` (2026-12-01) | 53 | Sin cambios |
| [kostja94/marketing-skills](https://github.com/kostja94/marketing-skills) | `ac823a1` (2026-11-07) | 177 | Prefijo `kostja-` solo si el nombre ya existía |
| [About-Intelligence/awesome-marketing-skills](https://github.com/About-Intelligence/awesome-marketing-skills) | `7d7baca` (2026-04-01) | 52 | Prefijo `awesome-` solo si el nombre ya existía |
| [vercel-labs/skills](https://github.com/vercel-labs/skills) | `71e158f` (2026-12-04) | 1 (`find-skills`) | Sin cambios |

`third_party/skills-manifest.json` recoge, para cada skill, el nombre instalado, el repositorio de origen, el nombre original y la ruta dentro del repo de origen. Las licencias (todas MIT) están en `third_party/licenses/`.

## Nombres repetidos

Cuando dos repos tenían una skill con el mismo nombre, se quedó sin prefijo la de coreyhaines31 (el repo original y el que más se mantiene). Después tiene prioridad kostja94 y por último About-Intelligence:

- kostja94 → `kostja-content-strategy`, `kostja-copywriting`, `kostja-influencer-marketing`, `kostja-link-building`, `kostja-programmatic-seo`, `kostja-public-relations`, `kostja-seo-audit`
- About-Intelligence → `awesome-ad-creative`, `awesome-ai-seo`, `awesome-analytics-tracking`, `awesome-churn-prevention`, `awesome-cold-email`, `awesome-content-strategy`, `awesome-copy-editing`, `awesome-copywriting`, `awesome-gtm-strategy`, `awesome-keyword-discovery`, `awesome-lead-magnets`, `awesome-marketing-ideas`, `awesome-marketing-psychology`, `awesome-pricing-strategy`, `awesome-programmatic-seo`, `awesome-referral-program`, `awesome-revops`, `awesome-sales-enablement`, `awesome-schema-markup`, `awesome-seo-audit`, `awesome-site-architecture`

## Cambios respecto al original

- **kostja94**: el repo agrupa las skills en carpetas por categoría (`seo/on-page/...`). Claude Code solo lee `.claude/skills/<nombre>/`, así que aquí están todas al mismo nivel. Cada carpeta usa el `name` del frontmatter, que a veces es distinto del nombre de la carpeta original (por ejemplo `pages/.../pricing` → `pricing-page-generator`).
- **About-Intelligence**: sus SKILL.md no traen el campo `name` que pide Claude Code. Se ha añadido usando el nombre de la carpeta. Los demás campos (`title`, `tags`, etc.) siguen ahí; Claude Code no los usa.
- **coreyhaines31**: algunos archivos de `references/` enlazan a `../../../tools/...`, la documentación de integraciones que está en la raíz de ese repo. Esa carpeta no se ha copiado (tampoco la copia `npx skills add`), así que esos enlaces no funcionan aquí.
- **vercel-labs/skills** es el CLI `npx skills`. Su única skill pensada para instalarse es `find-skills`. Las skills `triage` y `pr-labeling` son automatizaciones internas de ese repo y no se han instalado.

## Revisión de seguridad

Antes de instalar se revisó lo siguiente:

- No hay hooks, ni campos `allowed-tools`, ni enlaces simbólicos.
- Se buscaron patrones de riesgo (`curl | sh`, órdenes de ignorar instrucciones, envío de datos a terceros) y no apareció nada.
- Las skills incluyen tres scripts: `conversion-tracking/scripts/*.py` (generan recetas de GTM en local) y `reverse-engineer-marketing/scripts/teardown.mjs` (consulta APIs públicas como SEC, archive.org, iTunes y GitHub; solo envía `GITHUB_TOKEN` a api.github.com). Ninguno se ejecuta solo: solo corren si alguien lo pide.

## Actualizar

Las copias son fijas: no se actualizan solas. Para traer versiones nuevas, vuelve a clonar los cuatro repos y repite la copia con las mismas reglas de nombres.
