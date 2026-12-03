# Changelog

Todas as mudancas relevantes deste projeto sao registradas aqui, a partir de 2026-12-02 (o historico anterior esta no git).
Formato: [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/) · versionamento: [SemVer](https://semver.org/lang/pt-BR/).

## [Unreleased]

### Changed

- Gecko com arte nova da esteira de sprites: uma folha so com 9 animacoes (parado, andando, pulo, subida, queda, pouso, power-up, dano e derrota); o pouso com troca de cor toca a animacao de pouso.
- As 4 cores do gecko saem da mesma folha, recolorida ao carregar pelas rampas de cada cor (sombra, base e luz), no lugar de uma folha desenhada por cor.
- Gecko azul mais escuro (azul-marinho): em tons de cinza ele agora se distingue do gecko vermelho, para quem nao enxerga a diferenca de cor.

### Fixed

- Ranking online no export web: envio, apelido e leitura do placar nao falham mais com erro de descompressao (`result 8`) no navegador, no PC e no celular (addon ChumGames atualizado).
