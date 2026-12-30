<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { picoSearch } from '@chatwoot/pico-search';
import { useAlert } from 'dashboard/composables';
import { parseAPIErrorResponse } from 'dashboard/store/utils/api';
import KnowledgeAnswersAPI from 'dashboard/api/knowledgeAnswers';
import Button from 'dashboard/components-next/button/Button.vue';
import HoverActions from 'dashboard/components-next/hover-actions/HoverActions.vue';
import {
  BaseTable,
  BaseTableCell,
  BaseTableRow,
} from 'dashboard/components-next/table';
import TabBar from 'dashboard/components-next/tabbar/TabBar.vue';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import AnswerDialog from './components/AnswerDialog.vue';
import DocumentList from './components/DocumentList.vue';
import TryQuestion from './components/TryQuestion.vue';

const { t } = useI18n();

const answers = ref([]);
const isLoading = ref(true);
const searchQuery = ref('');
const editedAnswer = ref(null);
const answerToDelete = ref(null);
const activeTab = ref('answers');
const addedDocumentType = ref('');

const tabs = computed(() => [
  { key: 'answers', label: t('KNOWLEDGE.TABS.ANSWERS') },
  { key: 'documents', label: t('KNOWLEDGE.TABS.DOCUMENTS') },
]);

const activeTabIndex = computed(() =>
  tabs.value.findIndex(({ key }) => key === activeTab.value)
);

const showTab = ({ key }) => {
  activeTab.value = key;
  searchQuery.value = '';
};

const visibleAnswers = computed(() => {
  const query = searchQuery.value.trim();
  return query
    ? picoSearch(answers.value, query, ['question', 'answer'])
    : answers.value;
});

const headers = computed(() => [t('KNOWLEDGE.LIST.QUESTION'), '']);

const rowActions = computed(() => [
  { key: 'edit', icon: 'i-woot-edit-pen', label: t('KNOWLEDGE.LIST.EDIT') },
  {
    key: 'delete',
    icon: 'i-woot-bin',
    label: t('KNOWLEDGE.LIST.DELETE'),
    danger: true,
  },
]);

const fetchAnswers = async () => {
  try {
    const { data } = await KnowledgeAnswersAPI.get();
    answers.value = data.payload;
  } catch {
    useAlert(t('KNOWLEDGE.API.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const showSaved = saved => {
  answers.value = [
    ...answers.value.filter(({ id }) => id !== saved.id),
    saved,
  ].sort((a, b) => a.question.localeCompare(b.question));
};

const deleteAnswer = async () => {
  const { id } = answerToDelete.value;
  answerToDelete.value = null;
  try {
    await KnowledgeAnswersAPI.delete(id);
    answers.value = answers.value.filter(answer => answer.id !== id);
    useAlert(t('KNOWLEDGE.API.DELETED'));
  } catch (error) {
    useAlert(parseAPIErrorResponse(error));
  }
};

const onRowAction = (key, answer) => {
  if (key === 'edit') editedAnswer.value = answer;
  if (key === 'delete') answerToDelete.value = answer;
};

onMounted(fetchAnswers);
</script>

<template>
  <SettingsLayout
    :is-loading="isLoading"
    :loading-message="t('KNOWLEDGE.LIST.LOADING')"
  >
    <template #header>
      <BaseSettingsHeader
        v-model:search-query="searchQuery"
        :title="t('KNOWLEDGE.HEADER')"
        :description="t('KNOWLEDGE.DESCRIPTION')"
        :search-placeholder="
          t(
            activeTab === 'answers'
              ? 'KNOWLEDGE.LIST.SEARCH'
              : 'KNOWLEDGE.DOCUMENTS.SEARCH'
          )
        "
      >
        <template #tabs>
          <TabBar
            :tabs="tabs"
            :initial-active-tab="activeTabIndex"
            @tab-changed="showTab"
          />
        </template>
        <template #actions>
          <template v-if="activeTab === 'documents'">
            <Button
              :label="t('KNOWLEDGE.DOCUMENTS.ADD_PDF')"
              size="sm"
              variant="faded"
              color="slate"
              @click="addedDocumentType = 'pdf'"
            />
            <Button
              :label="t('KNOWLEDGE.DOCUMENTS.ADD_WEBSITE')"
              size="sm"
              @click="addedDocumentType = 'website'"
            />
          </template>
          <Button
            v-else
            :label="t('KNOWLEDGE.LIST.ADD')"
            size="sm"
            @click="editedAnswer = {}"
          />
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <TryQuestion />
      <DocumentList
        v-if="activeTab === 'documents'"
        :search-query="searchQuery"
        :added-type="addedDocumentType"
        @close-dialog="addedDocumentType = ''"
      />
      <BaseTable
        v-else
        :headers="headers"
        :items="visibleAnswers"
        :no-data-message="
          t(
            answers.length
              ? 'KNOWLEDGE.LIST.NO_RESULTS'
              : 'KNOWLEDGE.LIST.EMPTY'
          )
        "
      >
        <template #row="{ items }">
          <BaseTableRow
            v-for="answer in items"
            :key="answer.id"
            :item="answer"
            class="group"
          >
            <BaseTableCell class="w-full max-w-0">
              <button
                type="button"
                class="flex flex-col w-full min-w-0 gap-1 p-0 text-start"
                @click="editedAnswer = answer"
              >
                <span class="w-full truncate text-body-main text-n-slate-12">
                  {{ answer.question }}
                </span>
                <span class="w-full truncate text-body-main text-n-slate-11">
                  {{ answer.answer }}
                </span>
              </button>
            </BaseTableCell>
            <BaseTableCell align="end">
              <HoverActions
                :actions="rowActions"
                @action="key => onRowAction(key, answer)"
              />
            </BaseTableCell>
          </BaseTableRow>
        </template>
      </BaseTable>
    </template>

    <AnswerDialog
      v-if="editedAnswer"
      :answer="editedAnswer"
      @saved="showSaved"
      @close="editedAnswer = null"
    />

    <woot-delete-modal
      :show="Boolean(answerToDelete)"
      :on-close="() => (answerToDelete = null)"
      :on-confirm="deleteAnswer"
      :title="t('KNOWLEDGE.DELETE.TITLE')"
      :message="t('KNOWLEDGE.DELETE.MESSAGE')"
      :message-value="answerToDelete?.question"
      :confirm-text="t('KNOWLEDGE.DELETE.CONFIRM')"
      :reject-text="t('KNOWLEDGE.DELETE.CANCEL')"
    />
  </SettingsLayout>
</template>
