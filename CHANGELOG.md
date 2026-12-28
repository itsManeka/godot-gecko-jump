# Changelog

Todas as mudancas relevantes deste projeto sao registradas aqui, a partir de 2026-12-02 (o historico anterior esta no git).
Formato: [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/) · versionamento: [SemVer](https://semver.org/lang/pt-BR/).

## [Unreleased]

## [1.0.1] - 2026-12-27

### Fixed

- Na tela Conta, o toque ou clique que traz o jogo de volta ao foco não aciona mais o **Cancelar** do "Entrando..." e não aborta o login.
- Aula da primeira partida: a mão do gesto some enquanto o sinal de passo cumprido aparece.
- Ranking online: uma resposta que chega quando o jogo congela perto do prazo não é mais descartada (addon ChumGames 0.3.0).
- Apagar dados do ranking: se a sessão da conta caiu com o jogo aberto, o jogo pede para entrar de novo em vez de dizer "Dados apagados." com a conta ainda no servidor.
- Conta: quando a sessão expira ou a conta é trocada no meio de um envio, a pontuação de uma conta não vai mais para outra, e apagar os dados não atinge a conta que acabou de entrar.

## [1.0.0] - 2026-12-26

### Changed

- A dificuldade do Clássico (e dos modos que usam a mesma curva) agora sobe em 10 degraus curtos, com uma novidade por vez desde os primeiros pontos (plataformas menores, velocidade por linha, plataformas que caem, oscilação, plataformas que mudam de cor, vai-e-vem e as que piscam), em vez de 4 estágios longos em que as três últimas só apareciam aos 120 pontos. O teto passou de 120 para 150 pontos, e o cenário e a música continuam trocando 3 vezes por partida, agora em 52,5, 105 e 150 pontos (#69).
- Itens apoiados na plataforma, em vez de soltos no ar, e a aula agora diz "Pouse na plataforma": fica claro que o item se pega no pouso. Na aula, a seta some quando o passo é cumprido (#68).
- Revisao final da arte nova da esteira de sprites nas telas e nas 4 cores, com a verificacao automatica do jogo verde.
- Menu inicial com o logo novo do Gecko Jump e o layout das telas da esteira: botao **Jogar** (antes "Play") com a pele de destaque e a animacao de apertar, **Opções** e **Ranking** com icones de engrenagem e trofeu, e o placar em **Última pontuação** / **Melhor pontuação** numa placa clara.
- Pausa, HUD, HUD de power-up e tela de modos com as pecas e o movimento do kit de interface; na pausa os icones ficam junto do texto e o foco por teclado segue a ordem da tela (Continuar, Opções, Reiniciar, Sair).
- Cada modo tem a sua ilustracao na tela de modos; titulos e descricoes dos modos agora com acento ("Desafio diário", "Clássico").
- Gecko com arte nova da esteira de sprites: uma folha so com 9 animacoes (parado, andando, pulo, subida, queda, pouso, power-up, dano e derrota); o pouso com troca de cor toca a animacao de pouso.
- As 4 cores do gecko saem da mesma folha, recolorida ao carregar pelas rampas de cada cor (sombra, base e luz), no lugar de uma folha desenhada por cor.
- Gecko azul mais escuro (azul-marinho): em tons de cinza ele agora se distingue do gecko vermelho, para quem nao enxerga a diferenca de cor.
- Cenario novo da esteira de sprites nos 4 estagios (manha, ceu, por do sol e noite): ceu e tres camadas em parallax, com particulas animadas (folhas, fiapos, ciscos, cintilas) caindo em diagonal e acompanhando a subida.
- A nevoa da base virou uma nuvem opaca em duas faixas que deslizam em velocidades diferentes, na cor de cada cenario e trocando junto com ele.
- Plataformas com arte nova da esteira de sprites, uma familia por cor (mel, grama, gelo e cogumelo): animacao parada em loop, pouso, 3 estagios de rachadura desenhados na propria plataforma, quebra no lugar dos pedacos voando e troca de cor animada (sai a familia antiga, entra a nova).
- Azul do jogo mais escuro (`#166bd4`), igual ao gecko azul; a plataforma de gelo segue a mesma rampa.
- Itens pocao, relogio e coracao animados na plataforma, no icone e no HUD; o gecko toca a animacao `power-up` ao pegar um item e `dano` ao reaparecer pela Segunda chance.
- Opções, Privacidade, Apelido, Apagar dados, Fim de jogo e Ranking com as pecas e icones do kit de interface: sliders com trilho e puxador, campo do apelido com foco, pontos em destaque e marca de recorde novo na derrota, abas e linha do jogador destacada no ranking, que fecha pelo **X** no canto; textos com acento e alvos de toque de pelo menos 48 px, inclusive em tela com entalhe.
- Enviar pontuação ao ranking passa a exigir conta com e-mail confirmado e apelido; jogar, guardar o recorde e ver o ranking continuam sem conta.
- Na lista do ranking, apelidos longos são cortados no meio (começo, `...` e final) em vez de só no final, para distinguir nomes parecidos.

### Added

- Aula da primeira partida no Clássico e no Puro: o jogo acompanha andar, pular, borda, pousar na cor, trocar de cor, power-up, plataforma que racha, pousar numa plataforma que muda de cor e pousar numa que pisca, com o mundo parado e sem derrota (cair reposiciona o gecko); no último passo a tela volta a descer e 3 pousos seguidos concluem a aula. "Ver tutorial" nas opções repete a aula na próxima partida. Cada passo mostra uma frase curta e uma seta na plataforma-alvo.
- Aula da primeira partida também sem touchscreen: ensina com as teclas (setas e `Espaço`), com teclas desenhadas no kit de interface. Sem touchscreen, "Ver tutorial" abre essa aula.
- Efeitos de pouso (poeira e brilho), de pulo (salto), de quebra de plataforma e de recorde na placa de derrota.
- Build publicado com o ranking online ligado ao servidor de produção do ChumGames; em Privacidade, **Ver política** abre a política de produção. Builds de desenvolvimento e de pull request seguem com o ranking desligado.
- Conta no ranking online: tela **Conta** com entrar por e-mail e senha, criar conta, recuperar senha, confirmar o e-mail e entrar com o Google por código (o jogo mostra o código e você confere se a página mostra o mesmo). Convites não bloqueantes para entrar no Fim de jogo, no rodapé do ranking e na linha **Conta** da Privacidade; **Voltar** sempre segue sem conta. Ao entrar numa conta que já existe, o melhor recorde local de cada modo vai para ela. Com conta aberta, link **Excluir conta (site)**.
- No Android, **Entrar com Google** abre a lista de contas do Google por cima do jogo, sem sair para o navegador. Se ela não abrir, **Entrar pelo navegador** abre a página do login direto, sem um segundo botão; sem internet, a tela avisa.
- Ao voltar do navegador no login com Google, o jogo mostra "Entrando..." e conclui logo, sem esperar parado na tela do código.
- O diálogo de apelido avisa quando o apelido já está em uso e mantém o texto digitado.

### Fixed

- Pular baixo e pousar numa plataforma da cor certa não derruba mais o gecko depois de dar o ponto; nesse pouso a plataforma também volta a rachar e a entregar o item (#75).
- Atravessar a borda da tela não faz mais o gecko pousar numa plataforma de outra cor; no começo da partida ele continua ficando de pé na plataforma inicial, seja qual for a cor dela (#65).
- A Segunda chance devolve o gecko perto do centro da tela, de preferência numa plataforma parada, e não mais numa plataforma baixa (#66).
- Aula da primeira partida: a seta fica acima da poção sem cobri-la e aponta para a próxima plataforma da cor do gecko nos passos de rachar e de subir (#67).
- Gecko pousado encosta o pe na plataforma: a fresta de 1 a 2 px sumiu nas 4 cores, sem mudar a colisao. Andando, o pe levanta no quadro de passo e so o quadro de apoio toca a linha.
- Poeira, brilho e salto acompanham a tela quando ela desce, em vez de ficarem parados no ar, e nascem nos pés do gecko, rente à plataforma.
- A poeira de pouso aparece só quando o gecko pousa vindo de um pulo: andar para a plataforma vizinha e a derrota não levantam mais poeira.
- Correr no chão não solta mais poeira e cair pela borda não solta mais uma nuvem solta sobre a base; poeira, brilho e salto acompanham a plataforma móvel em que o gecko pousou ou de que pulou.
- Atrás da placa de Fim de jogo o mundo fica parado de verdade: a plataforma que troca de cor e o aviso de plataforma não mudam mais enquanto a derrota está aberta (#63).
- A cor alcançável das plataformas que mudam de cor e das que piscam passa a ser prevista para o instante do pouso, e uma plataforma que muda de cor nunca vem logo depois de outra numa linha móvel: o gecko sempre tem onde pousar na cor certa.
- Aula da primeira partida com os passos de power-up, plataforma que racha e subir mais legíveis (poção fora da nuvem, rachadura visível, folga nas bordas).
- Pulo com a tecla segurada nao da mais 2 impulsos (o som do pulo tocava duplicado); o impulso subiu para manter a mesma altura do pulo.
- Ranking online no export web: envio, apelido e leitura do placar nao falham mais com erro de descompressao (`result 8`) no navegador, no PC e no celular (addon ChumGames atualizado).
- Nos estágios mais difíceis, uma linha parada nunca tem as 3 plataformas mudando de cor: sempre sobra uma de cor fixa para o gecko pousar (#52).
- Export web: o áudio não deixa mais uma view da memória destacada quando ela cresce durante a mixagem (erro `Cannot perform Construct on a detached ArrayBuffer`, visto na issue #57; o vínculo dessa ocorrência com este caso não foi provado). Um script pós-export corrige o `index.js` no CI e nos exports locais.
