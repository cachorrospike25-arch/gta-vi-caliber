# Estado do projeto

Uma caixa só é marcada quando o recurso está integrado, roda dentro do jogo e
tem teste ou imagem que prove. O resto está escrito como falta.

## 1. Fundação

- [x] Estrutura modular, sinais globais, contratos entre módulos
- [x] Mapa-mestre da ilha: relevo, 18 regiões, malha viária, mais de 60 lugares
- [x] Sessão completa: menu, novo jogo, salvar, sair, continuar
- [x] Salvamento verificado por SHA-256, com cópia anterior
- [x] Verificação automática: formato, lint, compilação, testes, sessão
- [x] Exportação para Windows e Linux com teste de abertura no Linux

## 2. Mundo

- [x] Terreno, ruas e prédios por região, carregados aos poucos em volta do jogador
- [x] Vegetação, mobiliário urbano, semáforos, postes que acendem à noite
- [x] Mar com ondas, espuma e fundo mergulhável; lago na serra
- [x] 66 lugares no mapa: lojas, casas, bancos, oficinas, hospitais, delegacias
- [ ] Interiores em que se entra a pé. Hoje o atendimento é na porta

## 3. Jogo

- [x] Protagonista: andar, correr, pular, agachar, nadar, mergulhar, escalar, saltar obstáculos, planar
- [x] Inventário, equipamentos fictícios, coleta, combate com mira e corpo a corpo
- [x] Veículos com interior, painel, luzes, portas, dano, combustível e física por classe
- [x] Oficina: pintura, peças de desempenho e aparência, conserto
- [x] Trânsito que respeita semáforos e carros estacionados
- [x] Pessoas que andam, reagem, fogem e chamam a polícia
- [x] Polícia: cinco níveis, busca, perseguição, prisão, multa e apreensão
- [x] Economia: lojas, banco, imóveis, garagens, reputação por região
- [ ] Bloqueios de rua e helicóptero da polícia
- [ ] Barcos e aeronaves pilotáveis (a física de barco existe, falta o modelo)

## 4. Conteúdo

- [x] Campanha: 8 missões, com escolha de aliança e dois finais
- [x] 4 atividades paralelas: corrida, resgate no mar, entregas, fotografia
- [x] Elenco com aparência e diálogo próprios (texto, sem dublagem)
- [ ] Frota de 24 ou mais veículos. Existem 7: 5 carros e 2 motos
- [ ] Carros próprios para táxi, ambulância e caminhão

## 5. Acabamento

- [x] Céu, nuvens, sol, lua e estrelas ao longo do dia
- [x] Chuva, tempestade, neblina e chão molhado
- [x] Efeitos sonoros, música original, duas rádios, ambiência
- [x] Menus, HUD, minimapa, mapa, diário de missões, configurações, troca de teclas
- [x] Quatro níveis de qualidade gráfica
- [ ] Medição de quadros por segundo em placa de vídeo real

## 6. Entrega

- [x] Campanha inteira jogada por um robô, nas duas escolhas, sem erros
- [x] Builds exportados para Windows e Linux; o do Linux é aberto no teste
- [ ] Build do Windows aberto em um Windows de verdade
