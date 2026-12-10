import { themePrefix } from "virtual:theme";
import { i18n } from "discourse-i18n";

export default <template>
  <span class="sage-mark"><i></i>{{i18n
      (themePrefix "sage.header.brand")
    }}</span>
  {{#unless @outletArgs.minimized}}
    <span class="site-name">{{i18n
        (themePrefix "sage.header.site_name")
      }}</span>
  {{/unless}}
</template>
