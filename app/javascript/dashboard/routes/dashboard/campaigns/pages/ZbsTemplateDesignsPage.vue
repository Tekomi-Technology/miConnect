<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useMapGetter } from 'dashboard/composables/store';
import { useAlert } from 'dashboard/composables';
import { INBOX_TYPES } from 'dashboard/helper/inbox';
import ZbsTemplateDesignsAPI from 'dashboard/api/zbsTemplateDesigns';

import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import ZbsPresetPreview from '../components/ZbsPresetPreview.vue';

const { t } = useI18n();
const router = useRouter();
const inboxes = useMapGetter('inboxes/getInboxes');

const zaloOaInboxes = computed(() =>
  inboxes.value.filter(inbox => inbox.channel_type === INBOX_TYPES.ZALO_OA)
);
const inboxOptions = computed(() =>
  zaloOaInboxes.value.map(inbox => ({ value: inbox.id, label: inbox.name }))
);

const selectedInboxId = ref(zaloOaInboxes.value[0]?.id || '');
const designs = ref([]);
const presets = ref([]);
const isLoading = ref(false);

const STATUS_CLASSES = {
  draft: 'bg-n-alpha-2 text-n-slate-11',
  pending_review: 'bg-n-amber-3 text-n-amber-11',
  enabled: 'bg-n-teal-3 text-n-teal-11',
  rejected: 'bg-n-ruby-3 text-n-ruby-11',
  disabled: 'bg-n-alpha-2 text-n-slate-11',
};
const statusLabel = status =>
  ({
    draft: t('ZBS_DESIGNER.STATUS.DRAFT'),
    pending_review: t('ZBS_DESIGNER.STATUS.PENDING_REVIEW'),
    enabled: t('ZBS_DESIGNER.STATUS.ENABLED'),
    rejected: t('ZBS_DESIGNER.STATUS.REJECTED'),
    disabled: t('ZBS_DESIGNER.STATUS.DISABLED'),
  })[status];
const isEditable = design => ['draft', 'rejected'].includes(design.status);

const presetKey = preset => preset.key.toUpperCase();
const tagLabel = tag =>
  ({
    1: t('ZBS_DESIGNER.TAGS.TRANSACTION'),
    2: t('ZBS_DESIGNER.TAGS.CUSTOMER_CARE'),
    3: t('ZBS_DESIGNER.TAGS.PROMOTION'),
  })[tag];

const loadDesigns = async () => {
  if (!selectedInboxId.value) return;
  isLoading.value = true;
  try {
    const [designsResponse, presetsResponse] = await Promise.all([
      ZbsTemplateDesignsAPI.getAll(selectedInboxId.value),
      ZbsTemplateDesignsAPI.presets(selectedInboxId.value),
    ]);
    designs.value = designsResponse.data;
    presets.value = presetsResponse.data;
  } finally {
    isLoading.value = false;
  }
};

const openEditor = designId => {
  router.push({
    name: 'campaigns_zbs_template_edit',
    params: { inboxId: selectedInboxId.value, designId },
  });
};

const usePreset = preset => {
  router.push({
    name: 'campaigns_zbs_template_new',
    params: { inboxId: selectedInboxId.value },
    query: { preset: preset.key },
  });
};

const deleteDesign = async design => {
  await ZbsTemplateDesignsAPI.delete(selectedInboxId.value, design.id);
  useAlert(t('ZBS_DESIGNER.LIST.DELETED'));
  loadDesigns();
};

watch(zaloOaInboxes, value => {
  if (!selectedInboxId.value && value.length) {
    selectedInboxId.value = value[0].id;
  }
});
watch(selectedInboxId, loadDesigns, { immediate: true });
</script>

<template>
  <section class="flex flex-col w-full h-full overflow-hidden bg-n-surface-1">
    <header class="px-6">
      <div
        class="flex flex-wrap items-center justify-between w-full max-w-5xl gap-3 py-5 mx-auto"
      >
        <span class="text-heading-1 text-n-slate-12">
          {{ t('ZBS_DESIGNER.LIST.HEADER_TITLE') }}
        </span>
        <Select
          v-if="inboxOptions.length > 1"
          v-model="selectedInboxId"
          :options="inboxOptions"
        />
      </div>
    </header>
    <main class="flex-1 px-6 overflow-y-auto">
      <div class="flex flex-col w-full max-w-5xl gap-3 py-4 mx-auto">
        <p class="mb-0 text-sm text-n-slate-11">
          {{ t('ZBS_DESIGNER.LIST.DESCRIPTION') }}
        </p>
        <div v-if="isLoading" class="flex justify-center py-10">
          <Spinner />
        </div>
        <template v-else>
          <span class="mt-2 text-sm font-medium text-n-slate-12">
            {{ t('ZBS_DESIGNER.LIST.PRESETS_TITLE') }}
          </span>
          <div class="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
            <div
              v-for="preset in presets"
              :key="preset.key"
              class="flex flex-col gap-2 p-4 border rounded-xl border-n-weak"
            >
              <div class="flex items-start justify-between gap-2">
                <span class="text-sm font-medium text-n-slate-12">
                  {{ t(`ZBS_DESIGNER.PRESETS.${presetKey(preset)}.NAME`) }}
                </span>
                <span
                  class="px-2 py-0.5 text-xs rounded-md shrink-0 bg-n-alpha-2 text-n-slate-11"
                >
                  {{ tagLabel(preset.tag) }}
                </span>
              </div>
              <p class="mb-0 text-xs text-n-slate-11">
                {{ t(`ZBS_DESIGNER.PRESETS.${presetKey(preset)}.DESCRIPTION`) }}
              </p>
              <div class="flex-1 p-3 rounded-2xl bg-n-alpha-1">
                <ZbsPresetPreview :preset="preset" />
              </div>
              <Button
                :label="t('ZBS_DESIGNER.LIST.USE')"
                size="sm"
                slate
                faded
                class="self-start"
                :disabled="!selectedInboxId"
                @click="usePreset(preset)"
              />
            </div>
          </div>
          <span class="mt-4 text-sm font-medium text-n-slate-12">
            {{ t('ZBS_DESIGNER.LIST.YOUR_TEMPLATES') }}
          </span>
          <p v-if="!designs.length" class="mb-0 text-sm text-n-slate-11">
            {{ t('ZBS_DESIGNER.LIST.EMPTY') }}
          </p>
          <div
            v-for="design in designs"
            :key="design.id"
            class="flex flex-wrap items-center justify-between gap-3 px-4 py-3 border rounded-xl border-n-weak"
          >
            <div class="flex flex-col min-w-0 gap-1">
              <div class="flex items-center gap-2">
                <span class="text-sm font-medium truncate text-n-slate-12">
                  {{ design.name }}
                </span>
                <span
                  class="px-2 py-0.5 text-xs rounded-md"
                  :class="STATUS_CLASSES[design.status]"
                >
                  {{ statusLabel(design.status) }}
                </span>
              </div>
              <span
                v-if="design.status === 'rejected' && design.rejection_reason"
                class="text-xs text-n-ruby-11"
              >
                {{
                  t('ZBS_DESIGNER.LIST.REJECTED_REASON', {
                    reason: design.rejection_reason,
                  })
                }}
              </span>
              <span
                v-if="design.zalo_template_id"
                class="text-xs text-n-slate-11"
              >
                {{
                  t('ZBS_DESIGNER.LIST.ZALO_ID', {
                    id: design.zalo_template_id,
                  })
                }}
              </span>
            </div>
            <div class="flex items-center gap-2">
              <Button
                :label="
                  isEditable(design)
                    ? t('ZBS_DESIGNER.LIST.EDIT')
                    : t('ZBS_DESIGNER.LIST.VIEW')
                "
                size="sm"
                slate
                faded
                @click="openEditor(design.id)"
              />
              <Button
                v-if="isEditable(design)"
                icon="i-lucide-trash"
                size="sm"
                ruby
                faded
                @click="deleteDesign(design)"
              />
            </div>
          </div>
        </template>
      </div>
    </main>
  </section>
</template>
