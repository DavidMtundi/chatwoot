<script setup>
import { useI18n } from 'vue-i18n';

defineProps({
  entries: { type: Array, required: true },
  options: { type: Object, required: true },
});

const { t } = useI18n();

const formatReply = reply =>
  typeof reply === 'string' ? reply : JSON.stringify(reply, null, 2);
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
      <span v-if="entry.outcome === 'not_sent'" class="text-xs text-n-slate-11">
        {{ t('WORKFLOWS.HISTORY.NOT_SENT') }}
      </span>
      <span v-if="entry.missing?.length" class="text-xs text-n-slate-11">
        {{
          t('WORKFLOWS.HISTORY.MISSING', { details: entry.missing.join(', ') })
        }}
      </span>
      <span
        v-if="entry.answer"
        class="text-xs whitespace-pre-wrap break-words text-n-slate-11"
      >
        {{ t('WORKFLOWS.HISTORY.ANSWER', { answer: entry.answer }) }}
      </span>
      <span v-if="entry.category" class="text-xs text-n-slate-11">
        {{ t('WORKFLOWS.HISTORY.CATEGORY', { label: entry.category }) }}
      </span>
      <span
        v-if="entry.draft"
        class="text-xs whitespace-pre-wrap break-words text-n-slate-11"
      >
        {{ t('WORKFLOWS.HISTORY.DRAFT', { draft: entry.draft }) }}
      </span>
      <details v-if="entry.reply" class="text-xs text-n-slate-11">
        <summary class="cursor-pointer">
          {{ t('WORKFLOWS.HISTORY.API_REPLY') }}
        </summary>
        <pre
          class="p-2 mt-1 mb-0 overflow-auto text-xs whitespace-pre-wrap break-words rounded-md max-h-60 bg-n-alpha-2"
          >{{ formatReply(entry.reply) }}</pre
        >
      </details>
    </li>
  </ol>
</template>
