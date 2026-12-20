/// Launcher+'s own text, in English and Brazilian Portuguese. The host's
/// [LauncherStrings] cover the shared launcher text (search, loading,
/// launch); these cover what only Launcher+ shows. Like
/// denial_default_apps, the language follows Denial's locale.
library;

import 'package:flutter/widgets.dart';

import 'model/catalog.dart';
import 'model/tabs.dart';

/// The shell's locale as `language` or `language_COUNTRY`, `en` when there
/// is none.
String localeOf(BuildContext context) {
  final locale = Localizations.maybeLocaleOf(context);
  if (locale == null) return 'en';
  final country = locale.countryCode;
  return country == null || country.isEmpty
      ? locale.languageCode
      : '${locale.languageCode}_$country';
}

final class PlusStrings {
  const PlusStrings._({
    required this.settingsTitle,
    required this.openSettings,
    required this.closeSettings,
    required this.layoutTab,
    required this.lookTab,
    required this.motionTab,
    required this.favoritesTab,
    required this.behaviorTab,
    required this.resetSection,
    required this.mode,
    required this.modeGrid,
    required this.modeRofi,
    required this.position,
    required this.positionLayout,
    required this.positionCenter,
    required this.positionTop,
    required this.positionRise,
    required this.positionFollow,
    required this.fitPanel,
    required this.fitPanelHint,
    required this.gridSection,
    required this.rofiSection,
    required this.width,
    required this.height,
    required this.columns,
    required this.iconSize,
    required this.showFavorites,
    required this.showRecent,
    required this.showCategories,
    required this.paging,
    required this.pagingScroll,
    required this.pagingPages,
    required this.visibleRows,
    required this.secondaryText,
    required this.searchSymbol,
    required this.searchSymbolNone,
    required this.on,
    required this.off,
    required this.decrease,
    required this.increase,
    required this.theme,
    required this.themeFollow,
    required this.themeDark,
    required this.themeLight,
    required this.themeSolid,
    required this.opacity,
    required this.opacityHint,
    required this.accent,
    required this.accentDenial,
    required this.accentCustom,
    required this.accentHexHint,
    required this.fontSize,
    required this.labelLines,
    required this.lookNote,
    required this.openStyle,
    required this.closeStyle,
    required this.styleAuto,
    required this.styleFade,
    required this.styleScale,
    required this.styleSlideUp,
    required this.styleNone,
    required this.stagger,
    required this.hover,
    required this.hoverLift,
    required this.hoverGlow,
    required this.hoverWash,
    required this.hoverLiftHelp,
    required this.stageHeading,
    required this.dimBackground,
    required this.blurBackground,
    required this.blurBackgroundHelp,
    required this.clickOutside,
    required this.searchTween,
    required this.modeCrossfade,
    required this.launchPulse,
    required this.speed,
    required this.reduceMotion,
    required this.systemReducedMotion,
    required this.pluginResults,
    required this.searchScope,
    required this.scopeAll,
    required this.scopeName,
    required this.fuzzy,
    required this.rememberQuery,
    required this.hiddenApps,
    required this.noHiddenApps,
    required this.restore,
    required this.restoreAll,
    required this.behaviorNote,
    required this.favoritesRow,
    required this.addApp,
    required this.filterApps,
    required this.favoritesFull,
    required this.noFavorites,
    required this.favoritesHint,
    required this.notInstalled,
    required this.moveUp,
    required this.moveDown,
    required this.remove,
    required this.noMatches,
    required this.pressEscToClear,
    required this.noAppsMatchPrefix,
    required this.launch,
    required this.addFavorite,
    required this.removeFavorite,
    required this.hideApp,
    required this.itemMenu,
    required this.page,
    required this.categories,
  });

  static const PlusStrings english = PlusStrings._(
    settingsTitle: 'Launcher+ settings',
    openSettings: 'Launcher+ settings (Ctrl+,)',
    closeSettings: 'Close settings',
    layoutTab: 'Layout',
    lookTab: 'Look',
    motionTab: 'Motion',
    favoritesTab: 'Favorites',
    behaviorTab: 'Behavior',
    resetSection: 'Reset this section',
    mode: 'Mode',
    modeGrid: 'App grid',
    modeRofi: 'Rofi',
    position: 'Position',
    positionLayout: 'Default for this mode',
    positionCenter: 'Center',
    positionTop: 'Top center',
    positionRise: 'Rise to center (full screen)',
    positionFollow: 'Same as Denial',
    fitPanel: 'Fit panel',
    fitPanelHint: 'Fits the panel to this mode',
    gridSection: 'App grid',
    rofiSection: 'Rofi',
    width: 'Width',
    height: 'Height',
    columns: 'Columns',
    iconSize: 'Icon size',
    showFavorites: 'Show favorites',
    showRecent: 'Show recent apps',
    showCategories: 'Show categories',
    paging: 'Browse with',
    pagingScroll: 'Scroll',
    pagingPages: 'Pages',
    visibleRows: 'Visible rows',
    secondaryText: 'Extra info on the right',
    searchSymbol: 'Search symbol',
    searchSymbolNone: 'None',
    on: 'On',
    off: 'Off',
    decrease: 'Decrease',
    increase: 'Increase',
    theme: 'Theme',
    themeFollow: 'Follow Denial',
    themeDark: 'Dark glass',
    themeLight: 'Light glass',
    themeSolid: 'Solid',
    opacity: 'Panel opacity',
    opacityHint: 'For dark and light glass',
    accent: 'Highlight color',
    accentDenial: "Denial's color",
    accentCustom: 'Custom',
    accentHexHint: 'Color code (#RRGGBB)',
    fontSize: 'Font size',
    labelLines: 'Lines for app names',
    lookNote: "Blur and rounded corners are set in Denial's own settings.",
    openStyle: 'Open style',
    closeStyle: 'Close style',
    styleAuto: 'Auto',
    styleFade: 'Fade',
    styleScale: 'Scale',
    styleSlideUp: 'Slide up',
    styleNone: 'None',
    stagger: 'Icons appear one by one',
    hover: 'Hover effect',
    hoverLift: 'Lift',
    hoverGlow: 'Glow',
    hoverWash: 'Highlight',
    hoverLiftHelp: 'Raises the icon slightly. Paused while scrolling.',
    stageHeading: 'Background behind Launcher+',
    dimBackground: 'Dim background',
    blurBackground: 'Blur background',
    blurBackgroundHelp: "Uses Denial's transparency setting",
    clickOutside: 'Click outside to close',
    searchTween: 'Fade results while typing',
    modeCrossfade: 'Smooth switch between modes',
    launchPulse: 'Pulse when an app opens',
    speed: 'Speed',
    reduceMotion: 'Reduce motion',
    systemReducedMotion: 'Denial asks for reduced motion, so motion is off.',
    pluginResults: 'Results from other plugins',
    searchScope: 'Search matches',
    scopeAll: 'Name, keywords, categories',
    scopeName: 'Name only',
    fuzzy: 'Accept similar names',
    rememberQuery: 'Remember last search',
    hiddenApps: 'Hidden apps',
    noHiddenApps: 'No hidden apps. Right click an app to hide it.',
    restore: 'Restore',
    restoreAll: 'Restore all',
    behaviorNote: 'Launcher+ always closes after it opens an app.',
    favoritesRow: 'Favorites',
    addApp: '+ Add app',
    filterApps: 'Filter apps',
    favoritesFull: 'Favorites are full (20 apps).',
    noFavorites: 'No favorites yet.',
    favoritesHint: 'Ctrl+D adds the selected app to favorites',
    notInstalled: 'not installed',
    moveUp: 'Move up',
    moveDown: 'Move down',
    remove: 'Remove',
    noMatches: 'No matches',
    pressEscToClear: 'Press Esc to clear',
    noAppsMatchPrefix: 'No apps found for',
    launch: 'Launch',
    addFavorite: 'Add to favorites',
    removeFavorite: 'Remove from favorites',
    hideApp: 'Hide from Launcher+',
    itemMenu: 'App menu',
    page: 'Page',
    categories: {
      AppCategory.all: 'All',
      AppCategory.internet: 'Internet',
      AppCategory.development: 'Development',
      AppCategory.media: 'Media',
      AppCategory.graphics: 'Graphics',
      AppCategory.games: 'Games',
      AppCategory.office: 'Office',
      AppCategory.education: 'Education',
      AppCategory.system: 'System',
      AppCategory.utilities: 'Utilities',
    },
  );

  static const PlusStrings portuguese = PlusStrings._(
    settingsTitle: 'Configurações do Launcher+',
    openSettings: 'Configurações do Launcher+ (Ctrl+,)',
    closeSettings: 'Fechar configurações',
    layoutTab: 'Layout',
    lookTab: 'Aparência',
    motionTab: 'Animação',
    favoritesTab: 'Favoritos',
    behaviorTab: 'Comportamento',
    resetSection: 'Restaurar esta seção',
    mode: 'Modo',
    modeGrid: 'Grade de apps',
    modeRofi: 'Rofi',
    position: 'Posição',
    positionLayout: 'Padrão deste modo',
    positionCenter: 'Centro',
    positionTop: 'Topo, no centro',
    positionRise: 'Subir até o centro (tela cheia)',
    positionFollow: 'Igual ao Denial',
    fitPanel: 'Ajustar painel',
    fitPanelHint: 'Ajusta o painel a este modo',
    gridSection: 'Grade de apps',
    rofiSection: 'Rofi',
    width: 'Largura',
    height: 'Altura',
    columns: 'Colunas',
    iconSize: 'Tamanho do ícone',
    showFavorites: 'Mostrar favoritos',
    showRecent: 'Mostrar apps recentes',
    showCategories: 'Mostrar categorias',
    paging: 'Navegar com',
    pagingScroll: 'Rolagem',
    pagingPages: 'Páginas',
    visibleRows: 'Linhas visíveis',
    secondaryText: 'Informação extra à direita',
    searchSymbol: 'Símbolo da busca',
    searchSymbolNone: 'Nenhum',
    on: 'Ligado',
    off: 'Desligado',
    decrease: 'Diminuir',
    increase: 'Aumentar',
    theme: 'Tema',
    themeFollow: 'Seguir o Denial',
    themeDark: 'Vidro escuro',
    themeLight: 'Vidro claro',
    themeSolid: 'Sólido',
    opacity: 'Opacidade do painel',
    opacityHint: 'Para vidro escuro e claro',
    accent: 'Cor de destaque',
    accentDenial: 'Cor do Denial',
    accentCustom: 'Personalizada',
    accentHexHint: 'Color code (#RRGGBB)',
    fontSize: 'Tamanho da fonte',
    labelLines: 'Linhas para o nome do app',
    lookNote:
        'O desfoque e os cantos arredondados são definidos nas configurações '
        'do Denial.',
    openStyle: 'Estilo ao abrir',
    closeStyle: 'Estilo ao fechar',
    styleAuto: 'Automático',
    styleFade: 'Esmaecer',
    styleScale: 'Escala',
    styleSlideUp: 'Deslizar para cima',
    styleNone: 'Nenhum',
    stagger: 'Ícones aparecem um a um',
    hover: 'Efeito ao passar o mouse',
    hoverLift: 'Elevar',
    hoverGlow: 'Brilho',
    hoverWash: 'Realce',
    hoverLiftHelp: 'Eleva o ícone um pouco. Pausa durante a rolagem.',
    stageHeading: 'Fundo atrás do Launcher+',
    dimBackground: 'Escurecer o fundo',
    blurBackground: 'Desfocar o fundo',
    blurBackgroundHelp: 'Usa a opção de transparência do Denial',
    clickOutside: 'Clicar fora fecha',
    searchTween: 'Esmaecer resultados ao digitar',
    modeCrossfade: 'Transição suave entre modos',
    launchPulse: 'Pulsar ao abrir um app',
    speed: 'Velocidade',
    reduceMotion: 'Reduzir animações',
    systemReducedMotion:
        'O Denial pede animações reduzidas, então elas estão desligadas.',
    pluginResults: 'Resultados de outros plugins',
    searchScope: 'A busca considera',
    scopeAll: 'Nome, palavras-chave, categorias',
    scopeName: 'Só o nome',
    fuzzy: 'Aceitar nomes parecidos',
    rememberQuery: 'Lembrar última busca',
    hiddenApps: 'Apps ocultos',
    noHiddenApps:
        'Nenhum app oculto. Clique com o botão direito num app para ocultá-lo.',
    restore: 'Restaurar',
    restoreAll: 'Restaurar todos',
    behaviorNote: 'O Launcher+ sempre fecha depois de abrir um app.',
    favoritesRow: 'Favoritos',
    addApp: '+ Adicionar app',
    filterApps: 'Filtrar apps',
    favoritesFull: 'Os favoritos estão cheios (20 apps).',
    noFavorites: 'Nenhum favorito ainda.',
    favoritesHint: 'Ctrl+D adiciona o app selecionado aos favoritos',
    notInstalled: 'não instalado',
    moveUp: 'Subir',
    moveDown: 'Descer',
    remove: 'Remover',
    noMatches: 'Nada encontrado',
    pressEscToClear: 'Aperte Esc para limpar',
    noAppsMatchPrefix: 'Nenhum app encontrado para',
    launch: 'Abrir',
    addFavorite: 'Adicionar aos favoritos',
    removeFavorite: 'Remover dos favoritos',
    hideApp: 'Ocultar do Launcher+',
    itemMenu: 'Menu do app',
    page: 'Página',
    categories: {
      AppCategory.all: 'Todos',
      AppCategory.internet: 'Internet',
      AppCategory.development: 'Desenvolvimento',
      AppCategory.media: 'Mídia',
      AppCategory.graphics: 'Gráficos',
      AppCategory.games: 'Jogos',
      AppCategory.office: 'Escritório',
      AppCategory.education: 'Educação',
      AppCategory.system: 'Sistema',
      AppCategory.utilities: 'Utilitários',
    },
  );

  /// Portuguese for any `pt` locale, English otherwise.
  static PlusStrings forLocale(String locale) =>
      locale.startsWith('pt') ? portuguese : english;

  static PlusStrings of(BuildContext context) => forLocale(localeOf(context));

  final String settingsTitle;
  final String openSettings;
  final String closeSettings;
  final String layoutTab;
  final String lookTab;
  final String motionTab;
  final String favoritesTab;
  final String behaviorTab;
  final String resetSection;
  final String mode;
  final String modeGrid;
  final String modeRofi;
  final String position;
  final String positionLayout;
  final String positionCenter;
  final String positionTop;
  final String positionRise;
  final String positionFollow;
  final String fitPanel;
  final String fitPanelHint;
  final String gridSection;
  final String rofiSection;
  final String width;
  final String height;
  final String columns;
  final String iconSize;
  final String showFavorites;
  final String showRecent;
  final String showCategories;
  final String paging;
  final String pagingScroll;
  final String pagingPages;
  final String visibleRows;
  final String secondaryText;
  final String searchSymbol;
  final String searchSymbolNone;
  final String on;
  final String off;
  final String decrease;
  final String increase;
  final String theme;
  final String themeFollow;
  final String themeDark;
  final String themeLight;
  final String themeSolid;
  final String opacity;
  final String opacityHint;
  final String accent;
  final String accentDenial;
  final String accentCustom;
  final String accentHexHint;
  final String fontSize;
  final String labelLines;
  final String lookNote;
  final String openStyle;
  final String closeStyle;
  final String styleAuto;
  final String styleFade;
  final String styleScale;
  final String styleSlideUp;
  final String styleNone;
  final String stagger;
  final String hover;
  final String hoverLift;
  final String hoverGlow;
  final String hoverWash;
  final String hoverLiftHelp;
  final String stageHeading;
  final String dimBackground;
  final String blurBackground;
  final String blurBackgroundHelp;
  final String clickOutside;
  final String searchTween;
  final String modeCrossfade;
  final String launchPulse;
  final String speed;
  final String reduceMotion;
  final String systemReducedMotion;
  final String pluginResults;
  final String searchScope;
  final String scopeAll;
  final String scopeName;
  final String fuzzy;
  final String rememberQuery;
  final String hiddenApps;
  final String noHiddenApps;
  final String restore;
  final String restoreAll;
  final String behaviorNote;
  final String favoritesRow;
  final String addApp;
  final String filterApps;
  final String favoritesFull;
  final String noFavorites;
  final String favoritesHint;
  final String notInstalled;
  final String moveUp;
  final String moveDown;
  final String remove;
  final String noMatches;
  final String pressEscToClear;
  final String noAppsMatchPrefix;
  final String launch;
  final String addFavorite;
  final String removeFavorite;
  final String hideApp;
  final String itemMenu;
  final String page;
  final Map<AppCategory, String> categories;

  String noAppsMatch(String query) => '$noAppsMatchPrefix "$query"';
  String matchCount(int shown, int total) => '$shown/$total';
  String pageOf(int page, int count) => '${this.page} $page/$count';
}

/// Motion tab label for the saved `auto` style: Launcher+'s own scale.
const launcherMotionAutoLabel = 'Scale (auto)';

/// Motion tab label for the saved `scale` style.
const launcherMotionScaleLabel = 'Scale';

/// Note at the top of the Motion section. Portuguese comes from [localText].
const launcherMotionNote =
    'Choose how Launcher+ opens and closes. Denial may add its own effect too.';

/// Portuguese for English labels used by the settings controls; English and
/// unknown labels are returned unchanged.
String localText(BuildContext context, String value) {
  if (Localizations.maybeLocaleOf(context)?.languageCode != 'pt') return value;
  return const <String, String>{
        'Session button order': 'Ordem dos botões de sessão',
        'Size': 'Tamanho',
        'Content': 'Conteúdo',
        'Background': 'Fundo',
        'Text and shape': 'Texto e formato',
        'Opening and closing': 'Abertura e fechamento',
        'Icons': 'Ícones',
        'Settings section': 'Seção de configurações',
        'More appearance options': 'Mais opções de aparência',
        'More icon and animation options': 'Mais opções de ícones e animações',
        'More behavior options': 'Mais opções de comportamento',
        'Retry': 'Tentar novamente',
        'Retry saving settings': 'Tentar salvar as configurações novamente',
        "Couldn't save settings. Your changes are still here.":
            'Não foi possível salvar. Suas mudanças continuam aqui.',
        'Done': 'Concluir',
        'Reset': 'Redefinir',
        launcherMotionNote: 'Escolha como o Launcher+ abre e fecha. O Denial também pode somar um efeito próprio.',
        launcherMotionAutoLabel: 'Escala (auto)',
        launcherMotionScaleLabel: 'Escala',
        'Blur': 'Desfoque',
        'No apps found': 'Nenhum app encontrado',
        'Power and session': 'Energia e sessão',
        'Show button labels': 'Mostrar nomes dos botões',
        'Sleep': 'Suspender',
        'Hibernate': 'Hibernar',
        'Restart': 'Reiniciar',
        'Shut down': 'Desligar',
        'Session': 'Sessão',
        'Lock': 'Bloquear',
        'Log out': 'Sair da sessão',
        'Restart Denial': 'Reiniciar o Denial',
        'Move earlier': 'Mover antes',
        'Move later': 'Mover depois',
        'Button': 'Botão',
        'Menu': 'Menu',
        'Hidden': 'Oculto',
        'Cancel': 'Cancelar',
        'Confirm': 'Confirmar',
        "Switching users isn't available yet.":
            'Ainda não é possível trocar de usuário por aqui.',
        'Selection animation': 'Animação da seleção',
        'Favorites animation': 'Animação dos favoritos',
        'Animation between categories and pages':
            'Animação entre categorias e páginas',
        'Icon animation': 'Animação dos ícones',
        'Animate icons on open': 'Animar ícones ao abrir',
        'Highlight icons on hover': 'Destacar ícones ao passar o mouse',
        'Show tooltips on hover': 'Mostrar dicas ao passar o mouse',
        'Slide direction': 'Direção do movimento',
        'Up': 'Para cima',
        'Down': 'Para baixo',
        'Bottom': 'Embaixo',
        'Visible rows': 'Linhas visíveis',
        'Text size': 'Tamanho do texto',
        'Spacing': 'Espaçamento',
        'Dim background': 'Escurecer fundo',
        'Blur behind settings': 'Desfocar atrás das configurações',
        'All': 'Todos',
        'Open apps may close.': 'Os apps abertos podem ser fechados.',
      }[value] ??
      value;
}

/// Text for the launcher tabs, in English and Portuguese.
final class TabStrings {
  const TabStrings._(this._pt);

  static const en = TabStrings._(false);
  static const pt = TabStrings._(true);

  static TabStrings of(BuildContext context) =>
      localeOf(context).startsWith('pt') ? pt : en;

  final bool _pt;

  String get all => _pt ? 'Todos' : 'All';
  String get tabsTitle => _pt ? 'Abas' : 'Tabs';
  String get newTab => _pt ? 'Nova aba' : 'New tab';
  String get tabName => _pt ? 'Nome da aba' : 'Tab name';
  String get duplicate => _pt
      ? 'Já existe uma aba com esse nome'
      : 'A tab with this name already exists';
  String get restoreFavorites =>
      _pt ? 'Restaurar favoritos' : 'Restore Favorites';
  String get rename => _pt ? 'Renomear' : 'Rename';
  String get moveLeft => _pt ? 'Mover para a esquerda' : 'Move left';
  String get moveRight => _pt ? 'Mover para a direita' : 'Move right';
  String get deleteTab => _pt ? 'Excluir aba' : 'Delete tab';
  String get undo => _pt ? 'Desfazer' : 'Undo';
  String get tabsMenu => _pt ? 'Abas' : 'Tabs';
  String get back => _pt ? 'Voltar' : 'Back';
  String get addToNewTab => _pt ? 'Adicionar a nova aba…' : 'Add to new tab…';
  String get open => _pt ? 'Abrir' : 'Open';
  String get showTabBar => _pt ? 'Mostrar a barra de abas' : 'Show tab bar';
  String get favoritesFirst =>
      _pt ? 'Favoritos primeiro em Todos' : 'Favorites first in All';
  String get favoritesFirstForced => _pt
      ? 'Porque não há uma aba Favoritos'
      : 'Because there is no Favorites tab';
  String get noTabs => _pt
      ? 'Nenhuma aba. Crie uma com Nova aba.'
      : 'No tabs. Create one with New tab.';
  String get favoritesDeleted => _pt
      ? 'Aba Favoritos excluída. Os favoritos agora aparecem primeiro em Todos.'
      : 'Favorites tab deleted. Favorites now appear first in All.';
  String get clearSearch => _pt ? 'Limpar a busca' : 'Clear search';
  String get favorites => _pt ? 'Favoritos' : 'Favorites';
  String get tabMenu => _pt ? 'Menu da aba' : 'Tab menu';
  String get tabStrip => _pt ? 'Abas' : 'Tabs';
  String get restoreLimit => _pt
      ? 'Remova uma aba para restaurar esta.'
      : 'Remove a tab to restore this one.';
  String get viewTabs => _pt ? 'Ver abas' : 'View tabs';
  String get invalidDelete => _pt
      ? 'Os dados das abas são inválidos. Nada foi excluído.'
      : 'Tab data is invalid. Nothing was deleted.';
  String get invalidJournal => _pt
      ? 'Não foi possível ler as abas excluídas. Nada foi alterado.'
      : 'Deleted tabs could not be read. Nothing was changed.';
  String get invalidRestore => _pt
      ? 'Os dados das abas são inválidos. Nada foi restaurado.'
      : 'Tab data is invalid. Nothing was restored.';
  String restored(String name) => _pt ? '$name restaurada.' : 'Restored $name.';
  String restoreConflict(String name) => _pt
      ? 'Já existe uma aba chamada $name. Renomeie para restaurar.'
      : 'A tab named $name already exists. Rename to restore.';
  String validationError(String message) =>
      _pt ? 'Erro: $message' : 'Error: $message';
  String get noApps => _pt ? 'Nenhum app' : 'No apps';

  /// The Favorites tab keeps its stored English name until renamed; it is
  /// shown in the person's language.
  String nameOf(LauncherTab tab) =>
      tab.isFavorites && tab.name == 'Favorites' ? favorites : tab.name;

  String deleted(String name) => _pt
      ? '$name excluída. Os apps não foram removidos.'
      : '$name deleted. Apps were not removed.';
  String emptyTab(String name) => _pt
      ? 'Nenhum app em $name ainda. Clique com o botão direito em um app '
            'em Todos e escolha Adicionar a $name.'
      : 'No apps in $name yet. Right-click an app in All and choose Add to '
            '$name.';
  String addTo(String name) => _pt ? 'Adicionar a $name' : 'Add to $name';
  String addedTo(String name) => _pt ? 'Adicionado a $name' : 'Added to $name';
  String removeFrom(String name) =>
      _pt ? 'Remover de $name' : 'Remove from $name';
  String removedFrom(String name) =>
      _pt ? 'Removido de $name' : 'Removed from $name';
  String appCount(int count) => _pt
      ? (count == 1 ? '1 app' : '$count apps')
      : (count == 1 ? '1 app' : '$count apps');
  String noMatch(String query) => _pt
      ? 'Nenhum app encontrado para "$query".'
      : 'No apps found for "$query".';
}
