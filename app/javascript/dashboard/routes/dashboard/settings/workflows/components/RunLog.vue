<script setup>
import { useI18n } from 'vue-i18n';

defineProps({
  entries: { type: Array, required: true },
  options: { type: Object, required: true },
});

const { t } = useI18n();
</script>

<template>
  <ol class="flex flex-col gap-2 p-0 m-0 list-none">
    <li
      v-for="(entry, index) in entries"
      :key="index"
      class="flex flex-col gap-1 px-3 py-2 text-sm rounded-lg bg-n-alpha-1"
    >
      <span class="flex items-center justify-between gap-2">
        <span class="truncate text-n-slate-12">
          {{ options.stepTitle(entry) }}
        </span>
        <span
          class="shrink-0"
          :class="
            entry.outcome === 'failed' ? 'text-n-ruby-11' : 'text-n-teal-11'
          "
        >
          {{ t(`WORKFLOWS.OUTCOMES.${entry.outcome.toUpperCase()}`) }}
        </span>
      </span>
      <span v-if="entry.error" class="text-xs text-n-ruby-11">
        {{ entry.error }}
      </span>
    </li>
  </ol>
</template>
