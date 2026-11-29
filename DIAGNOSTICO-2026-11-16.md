# CastIt — diagnóstico de retorno à App Store
Data: 16/11/2026. Repositório: https://github.com/guilermebarciki/CastIt
Commit auditado: 0cb08176bfdbc348e70d65cea6de0bddd68141d1 (04/03/2022).

## Parecer
Ainda não é possível declarar o aplicativo pronto para reativação. Há defeitos confirmados no código, dependências antigas e pendências de validação nas contas externas. Nenhuma correção, publicação, push ou issue foi feita nesta auditoria. O código rastreado está intacto. Não havia issues no repositório na consulta.

O motivo de remoção por inatividade foi informado por Guilerme; o aviso da Apple e o estado do aplicativo no App Store Connect não foram consultados. A wiki não tinha página do CastIt, e a busca por threads não encontrou histórico.

## Evidências e limites da verificação
- Inventário dos 25 arquivos Swift, configurações do projeto, plist, entitlements, Podfile e lock; leitura direcionada dos fluxos de anúncios, consentimento, Game Center e estados do jogo.
- Ambiente disponível: Xcode 26.2, SDK de simulador iOS 26.2. CocoaPods não encontrado no PATH e diretório Pods ausente (ignorado pelo Git, algo normal para esse fluxo).
- Tentativa Release no simulador: xcodebuild -workspace CastIt.xcworkspace -scheme CastIt -configuration Release -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath audit-output/DerivedData CODE_SIGNING_ALLOWED=NO build.
- Resultado: BUILD FAILED, antes de compilar o código, por ausência de Pods-CastIt.release.xcconfig e listas de frameworks. Log: audit-build.log.
- Isso comprova falta de preparação do ambiente, NÃO incompatibilidade já demonstrada do Swift com Xcode 26. Não instalei ferramentas nem atualizei dependências durante o diagnóstico.
- Não foram executados testes em dispositivo, teste de anúncios, archive assinado, validação de upload ou consultas aos painéis App Store Connect, AdMob, Firebase e Meta. Não há target de testes encontrado.
- A versão em produção pode diferir deste commit: comparar com o último build no App Store Connect é obrigatório.

## Diagnóstico dos anúncios
1. Podfile.lock fixa Google-Mobile-Ads-SDK 9.0.0. A linha 9 entrou em sunset em 30/06/2025; o Google informa risco de no fill por interrupção de entrega nessas versões. É uma hipótese forte para falha atual, não prova da causa histórica. Precisamos da data da falha, versão realmente publicada e erros/relatórios da conta.
2. Os banners de MenuSceneViewController e GameViewController chamam load durante a criação, antes de configurar rootViewController. Criam GADBannerView sem tamanho explícito e atribuem apenas frame depois. A integração precisa seguir a API de tamanho adaptativo e ordem de configuração do SDK escolhido. Não há delegate para diagnóstico de falhas do banner.
3. Não foi encontrada inicialização explícita do Google Mobile Ads no código. Regularizar a sequência de inicialização e consentimento.
4. Rewarded e interstitial só registram falha de carga no console; não há recuperação após erro de carregamento. didFailToPresent apenas imprime mensagem, sem limpar estado/recuperar.
5. showRewardedAD marca showingRewardAd antes de verificar disponibilidade. O botão pausa o jogo e interrompe a música mesmo sem anúncio carregado; não há feedback de indisponibilidade. O jogador pode ficar sem resposta ao clicar, embora ainda exista fechar.
6. As instâncias fullscreen não são anuladas após uso. A nova carga só acontece no dismiss e pode falhar sem recuperação.
7. GameScene.timeForAD é zero: toda primeira morte elegível tenta interstitial, independentemente do tempo jogado. Definir frequência e evitar sequência intrusiva com rewarded.
8. Menu remove seu banner ao abrir ranking ou jogo e não há rotina de restauração no retorno. É uma causa independente de desaparecimento do banner durante a navegação.
9. IDs de produção estão no código; não há separação encontrada para testes. Verificar anúncios com IDs oficiais de teste/dispositivo de teste; não clicar em anúncios de produção para validar.

## Backlog recomendado para Kero
Cada item deve virar uma issue separada, com evidência, prioridade, dependências e critérios abaixo. P0 = bloqueia prontidão; P1 = corrigir/validar antes de liberar. São propostas de trabalho futuro, não autorização para iniciar implementação.

### 1. P0 — Restaurar build reproduzível e atualizar dependências
Evidência: build bloqueado por dependências ausentes; Firebase Analytics 8.9.1, Crashlytics 8.9.0, Meta 12.3.2, Ads 9.0.0 e UMP 2.0.0. Podfile sem versão/plataforma explícitas.
Escopo: escolher versões suportadas e compatíveis, documentar instalação local, travar resolução, ajustar APIs e scripts Crashlytics. Avaliar remover Meta se não houver necessidade atual. SPM é uma opção para reduzir manutenção; não é necessário reescrever o jogo.
Aceite: checkout limpo com instalação documentada, build Debug/Release em simulador, archive de dispositivo com Xcode/SDK exigidos pela Apple e relatório de validação; dependências e versão mínima iOS deliberadas e documentadas. Compilar com SDK atual não exige automaticamente elevar o iOS mínimo a 26.
Dependência: decisões de SDK precedem implementação final de anúncios/privacidade.

### 2. P0 — Corrigir consentimento e rastreamento desde a inicialização
Evidência: AppDelegate inicializa Firebase e habilita coleta de ID/publicidade/eventos Meta antes de ATT. Apenas denied desabilita; restricted e notDetermined não corrigem o estado previamente habilitado. FALSE no plist está como string para flags Meta, e o código as sobrepõe. Existe descrição ATT no build setting; não é um caso de chave ausente.
UMP aparece como dependência transitiva, mas não foi encontrada implementação de consulta, formulário ou opção de revisão.
Aceite: SDKs configurados de forma conservadora antes da inicialização; rastreamento só quando autorizado; todos os estados ATT tratados, inclusive mudança em Ajustes; consentimento regional via UMP/CMP adequada, checagem de canRequestAds antes das solicitações e acesso às opções quando exigido. Validar primeira instalação, recusa, autorização, restrição, retorno e falha de rede. ATT e consentimento regional têm finalidades diferentes; recusar ATT não significa automaticamente proibir anúncios contextuais.

### 3. P0 — Recuperar banner, interstitial e rewarded com estados de erro
Evidência: problemas 2–9 acima, principalmente GameViewController.swift, MenuSceneViewController.swift e GameScene.swift.
Aceite: inicialização ordenada, banner adaptativo dentro da safe area e restaurado ao voltar ao menu; fullscreen de uso único, estado limpo em sucesso/falha e recarga controlada; botão de recompensa informa disponibilidade e impede cliques repetidos; nenhuma recompensa em erro/cancelamento e exatamente uma quando o SDK confirma; jogo e áudio recuperam estado após fechar/falhar; frequência de interstitial definida.
Verificação: três formatos com IDs de teste em dispositivo, com rede, offline, no fill, falha de apresentação, fechamento e sessões repetidas. Logs devem registrar domínio/código de erro e response info apropriada sem dados pessoais.
Depende de 1 e 2. A conta pode continuar bloqueando anúncios mesmo depois destes ajustes.

### 4. P0 — Auditar conta AdMob e descobrir causa histórica da interrupção
Evidência: SDK em sunset é fato; estado da conta, inventário e cronologia são desconhecidos.
Aceite: confirmar app e unidades existentes, vínculo com o aplicativo/loja correto, revisão de prontidão, Policy Center, restrições de entrega, status/verificação de app-ads.txt e domínio; conferir relatórios de requests, match/fill e impressões no período da queda; registrar versão publicada e erros usando Ad Inspector após atualizar SDK. Se uma exigência não se aplicar ao app legado, documentar isso em vez de presumir obrigação de app novo.
Dependências externas: acesso de leitura ao AdMob e controle do domínio apenas se houver correção futura. Não recriar app/unidades sem necessidade.
Separar evidência de recuperação técnica com anúncios de teste da elegibilidade real de monetização.

### 5. P0 — Eliminar crashes e inconsistências do Game Center
Evidência: AppDelegate chama authenticateLocalPlayer(presentingVC: nil); o callback em LeaderBoardManager.swift força presentingVC! caso o sistema entregue tela de login. Há ainda error! e leaderboardIdentifer! sem garantia de valor. Menu configura outra autenticação, o que não torna seguro depender da ordem dos callbacks.
Aceite: autenticar com apresentador válido e visível, sem force unwrap de opcionais externos; lidar com login cancelado, erro e placar ausente; permitir jogar offline e sem Game Center; validar envio e leitura de pontuação; verificar entitlement/capability no archive e leaderboard no App Store Connect. O arquivo de entitlements contém só push de desenvolvimento; verificar necessidade de push e configuração real de distribuição.

### 6. P0 — Regularizar privacidade, manifestos e dados declarados
Evidência: nenhum PrivacyInfo.xcprivacy no código rastreado; SDKs antigos; nenhum link de política/fluxo de privacidade encontrado no Swift ou storyboard em revisão estática. Manifestos dos SDKs não puderam ser inspecionados sem dependências.
Aceite: SDKs com manifestos/assinaturas aplicáveis, inventário das APIs com required reasons (inclusive transitivas), manifesto próprio se necessário, relatório de privacidade do archive e declarações App Privacy coerentes com coleta efetiva; política acessível dentro do app e na loja; suporte acessível; confirmar público/classificação etária e configurações de anúncios correspondentes.
Não adicionar um manifesto vazio para marcar item como concluído. Validar conteúdo e archive.

### 7. P1 — Validar experiência completa, layout e ciclo de vida
Evidência: jogo universal iPhone/iPad em landscape; overlays com dimensões fixas, banner em frame inferior e botão de pausa fora da safe area. appMovedToBackground limpa o gesto, mas não chama pauseGame; retorno é vazio. Comportamento efetivo do SpriteKit precisa de teste.
Aceite: menu → tutorial/intro → partida → pausa/retorno → morte → rewarded/recusa → game over → nova partida/menu/ranking; verificar áudio, interrupções, background/foreground, pontuação, toque e ausência de elementos cortados em iPhone pequeno/com recorte e iPad suportados. Repetir partidas/navegação para observar retenção de memória (overlays retêm GameViewController; este os retém), estabilidade e frames. Testar permissões e rede ruim. Registrar dispositivos, SO, falhas e evidências; automatizar só os estados críticos quando da correção.

### 8. P0 — Confirmar condições de reativação no App Store Connect
Evidência: motivo relatado por Guilerme, sem inspeção do painel. Projeto informa versão 1.0/build 3 e bundle br.com.guilermebarciki.Cast-It.
Aceite: obter aviso exato de remoção e caminho de atualização; confirmar registro existente, bundle, último build, conta Developer/contratos, disponibilidade por território, versão/build novos, assinatura/capabilities, questionário etário atualizado, privacidade, URLs e screenshots atuais. Preparar notas de revisão para login opcional e anúncios. Archive validado e checklist de TestFlight/revisão documentado.
Esta issue prepara e verifica; upload, submissão e publicação ficam para autorização futura. Aprovação final depende da Apple.

## Ordem e esforço preliminar
Primeiro 4 e 8 em leitura para descobrir bloqueios de conta; depois 1, 2, 3, 5 e 6; fechar com 7 e validação de 8.
Para este app existente, estimativa de engenharia para versão candidata utilizável: 6–12 dias úteis, confiança média-baixa, assumindo acesso às contas, assets utilizáveis e ausência de mudanças de produto. Não inclui espera por revisão Apple/Google nem eventuais recursos contra bloqueios. Só recuperar compilação/anúncio de teste seria uma prova técnica, insuficiente para produção.
Sem novos servidores de jogo identificados. Dependências operacionais: Apple/Game Center, AdMob, Firebase e Meta se mantida. Não há motivo identificado para criar backend. Crescimento exige observar crashes, receita/fill, tráfego inválido e atualização periódica dos SDKs; receita de anúncios não está garantida por teste funcional.

## Condição para declarar pronto
Todas as issues bloqueantes resolvidas e evidenciadas, jornada verificada em dispositivos, archive validado, contas sem impedimentos conhecidos e metadados coerentes. Para declarar ativo, adicionalmente aprovação e disponibilidade efetivas na loja. Neste diagnóstico: NÃO PRONTO; sem evidência suficiente para atestar conformidade total.

## Fontes oficiais consultadas
- Apple, SDK mínimo de upload: https://developer.apple.com/news/upcoming-requirements/?id=04282026a
- Apple, SDKs de terceiros/manifestos: https://developer.apple.com/support/third-party-SDK-requirements/
- Apple, diretrizes (privacidade, ATT, anúncios): https://developer.apple.com/app-store/review/guidelines/
- Apple, App Privacy: https://developer.apple.com/app-store/app-privacy-details/
- Google, sunset (9.x em 30/06/2025): https://developers.google.com/admob/ios/deprecation
- Google, UMP: https://developers.google.com/admob/ios/privacy
- Google, prontidão: https://support.google.com/admob/answer/10564477
- Google, verificação app-ads.txt e escopo de apps novos: https://support.google.com/admob/answer/14538460
