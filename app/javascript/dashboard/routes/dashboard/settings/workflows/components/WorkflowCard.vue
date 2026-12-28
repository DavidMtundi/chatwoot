<script setup>
import { useI18n } from 'vue-i18n';
import Icon from 'dashboard/components-next/icon/Icon.vue';

defineProps({
  title: { type: String, required: true },
  subtitle: { type: String, default: '' },
  icon: { type: String, required: true },
  selected: { type: Boolean, default: false },
  incomplete: { type: Boolean, default: false },
  unreachable: { type: Boolean, default: false },
  isTrigger: { type: Boolean, default: false },
  // Result of this step in the test or run being shown.
  outcome: { type: String, default: '' },
});

const { t } = useI18n();
</script>

<template>
  <!-- The bottom padding keeps the text clear of the output buttons on the card's lower edge. -->
  <button
    type="button"
    class="absolute flex items-center gap-3 px-3 pb-3 text-start rounded-xl bg-n-solid-2 outline outline-1 shadow-sm select-none touch-none cursor-grab active:cursor-grabbing"
    :class="{
      'outline-2 outline-n-brand': selected,
      'outline-n-ruby-8': !selected && (incomplete || outcome === 'failed'),
      'outline-n-teal-8':
        !selected && !incomplete && outcome && outcome !== 'failed',
      'outline-n-container': !selected && !incomplete && !outcome,
      'opacity-60': unreachable,
    }"
  >
    <span
      class="flex items-center justify-center rounded-lg size-9 shrink-0"
      :class="
        isTrigger ? 'bg-n-brand text-white' : 'bg-n-alpha-2 text-n-slate-12'
      "
    >
      <Icon :icon="icon" class="size-4" />
    </span>
    <span class="flex flex-col flex-1 min-w-0 gap-0.5">
      <span class="text-sm font-medium truncate text-n-slate-12">
        {{ title }}
      </span>
      <span v-if="incomplete" class="text-xs truncate text-n-ruby-11">
        {{ t('WORKFLOWS.CANVAS.INCOMPLETE') }}
      </span>
      <span v-else-if="unreachable" class="text-xs truncate text-n-amber-11">
        {{ t('WORKFLOWS.CANVAS.UNREACHABLE') }}
      </span>
      <span v-else class="text-xs break-words line-clamp-2 text-n-slate-11">
        {{ subtitle }}
      </span>
    </span>
    <span
      v-if="outcome"
      class="absolute -top-2.5 end-2 px-2 py-0.5 text-xs rounded-full"
      :class="
        outcome === 'failed'
          ? 'bg-n-ruby-9 text-white'
          : 'bg-n-teal-9 text-white'
      "
    >
      {{ t(`WORKFLOWS.OUTCOMES.${outcome.toUpperCase()}`) }}
    </span>
  </button>
</template>
