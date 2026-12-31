# Maré de Ferro

Jogo original de mundo aberto em **Ilhavera**, um estado-ilha de estaleiros,
praias, serra e cidade grande. Você é **Ravi Monteiro**, mergulhador de
resgate, e a sua irmã desapareceu junto com o cargueiro *Estrela de Ferro*.

Feito em [Godot 4.6](https://godotengine.org), em GDScript tipado, com modelos,
texturas, sons e música próprios ou de domínio público.

> Projeto independente. Não tem ligação com a Rockstar Games nem com a Take-Two
> e não contém nada de Grand Theft Auto. O nome do repositório veio do projeto
> de código aberto (MIT) que serviu de base técnica.

## Jogar

Instale o Godot 4.6.3 e o git-lfs, depois:

```bash
git lfs install
git clone -b claude/charming-mendel-byga1i https://github.com/cachorrospike25-arch/gta-vi-caliber.git
cd gta-vi-caliber
godot -e --path game     # primeira vez: espere a importação e aperte F5
```

Controles, exportação para Windows e Linux e solução de problemas estão em
[docs/BUILDING.md](docs/BUILDING.md).

## Estado

Jogável do começo ao fim: 8 missões principais com dois finais, 4 atividades
paralelas, ilha explorável, polícia, economia e oficina. O que funciona e o que
falta está em [docs/ROADMAP.md](docs/ROADMAP.md).

## Documentação

| Documento | Conteúdo |
| --- | --- |
| [docs/GDD.md](docs/GDD.md) | universo, história, elenco, direção visual |
| [docs/VISION.md](docs/VISION.md) | pilares e regras do projeto |
| [docs/ROADMAP.md](docs/ROADMAP.md) | o que funciona e o que falta |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | módulos, inicialização, testes, orçamento |
| [docs/CONTRACTS.md](docs/CONTRACTS.md) | o que um módulo pode usar do outro |
| [docs/modules/](docs/modules/) | detalhe de cada módulo |
| [docs/ASSETS.md](docs/ASSETS.md) | origem e licença de cada arquivo |
| [CONTRIBUTING.md](CONTRIBUTING.md) | como contribuir |

## Licença

Código [MIT](LICENSE), conteúdo [CC BY 4.0](LICENSE-ASSETS).
