<script setup>
import { computed, reactive, ref, watch, onMounted } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute, useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import ZbsTemplateDesignsAPI from 'dashboard/api/zbsTemplateDesigns';
import { ZALO_BANK_BINS } from 'dashboard/helper/zaloBankBins';

import Button from 'dashboard/components-next/button/Button.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import TextArea from 'dashboard/components-next/textarea/TextArea.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import ZbsTemplateTypeFields from '../components/ZbsTemplateTypeFields.vue';

const { t } = useI18n();
const route = useRoute();
const router = useRouter();

const inboxId = Number(route.params.inboxId);
const designId = ref(
  route.params.designId ? Number(route.params.designId) : null
);

const PARAM_PATTERN = /<([a-zA-Z0-9_]+)>/g;
// Zalo's limits for ZBS templates.
const MAX_IMAGE_BYTES = 500 * 1024;
const MAX_BUTTONS = 2;
// Template types: 1 custom, 3 payment request, 4 voucher, 5 service rating, and the tags each allows.
const TYPE_TAGS = { 1: [1, 2, 3], 3: [1, 3], 4: [1, 2, 3], 5: [2] };
// Params placed in these fields must have the Zalo type given here.
const FIELD_PARAM_TYPES = {
  amount: 14,
  note: 15,
  start_date: 11,
  end_date: 11,
  voucher_code: 4,
};

const ratingItems = count =>
  Array.from({ length: count }, (_, index) => ({
    rate: index + 1,
    title: '',
    question: '',
    answers_text: '',
    thanks: '',
    description: '',
  }));

const state = reactive({
  name: '',
  templateType: 1,
  tag: 1,
  note: '',
  status: 'draft',
  rejectionReason: '',
  header: { type: 'logo', light: null, dark: null, image: null },
  title: '',
  blocks: [{ type: 'paragraph', text: '' }],
  buttons: [],
  params: [],
  payment: {
    bank_code: '',
    account_name: '',
    bank_account: '',
    amount: '',
    note: '',
  },
  voucher: {
    name: '',
    condition: '',
    start_date: '',
    end_date: '',
    voucher_code: '',
  },
  rating: { option: 'five_stars', items: ratingItems(5) },
});
const isSaving = ref(false);
const uploadingSlot = ref('');
const errorMessage = ref('');
const showProblems = ref(false);

const isEditable = computed(() => ['draft', 'rejected'].includes(state.status));

// Zalo's parameter types for ZBS templates, with their maximum lengths.
const PARAM_TYPES = computed(() => [
  { value: 1, max: 30, label: t('ZBS_DESIGNER.PARAM_TYPES.CUSTOMER_NAME') },
  { value: 2, max: 15, label: t('ZBS_DESIGNER.PARAM_TYPES.PHONE') },
  { value: 3, max: 200, label: t('ZBS_DESIGNER.PARAM_TYPES.ADDRESS') },
  { value: 4, max: 30, label: t('ZBS_DESIGNER.PARAM_TYPES.CODE') },
  { value: 5, max: 30, label: t('ZBS_DESIGNER.PARAM_TYPES.LABEL') },
  { value: 6, max: 30, label: t('ZBS_DESIGNER.PARAM_TYPES.STATUS') },
  { value: 7, max: 50, label: t('ZBS_DESIGNER.PARAM_TYPES.CONTACT') },
  { value: 8, max: 5, label: t('ZBS_DESIGNER.PARAM_TYPES.GENDER') },
  { value: 9, max: 200, label: t('ZBS_DESIGNER.PARAM_TYPES.PRODUCT') },
  { value: 10, max: 20, label: t('ZBS_DESIGNER.PARAM_TYPES.QUANTITY') },
  { value: 11, max: 20, label: t('ZBS_DESIGNER.PARAM_TYPES.TIME') },
  { value: 13, max: 200, label: t('ZBS_DESIGNER.PARAM_TYPES.URL') },
  { value: 14, max: 12, label: t('ZBS_DESIGNER.PARAM_TYPES.CURRENCY') },
  { value: 15, max: 90, label: t('ZBS_DESIGNER.PARAM_TYPES.TRANSFER_NOTE') },
]);
const paramTypeOptions = computed(() =>
  PARAM_TYPES.value.map(type => ({
    value: type.value,
    label: `${type.label} (≤${type.max})`,
  }))
);
const buttonTypeOptions = computed(() => [
  { value: 1, label: t('ZBS_DESIGNER.BUTTON_TYPES.WEBSITE') },
  { value: 2, label: t('ZBS_DESIGNER.BUTTON_TYPES.PHONE') },
  { value: 3, label: t('ZBS_DESIGNER.BUTTON_TYPES.OA_PAGE') },
  { value: 4, label: t('ZBS_DESIGNER.BUTTON_TYPES.MINI_APP') },
  { value: 7, label: t('ZBS_DESIGNER.BUTTON_TYPES.OTHER_MINI_APP') },
]);
// What a button's content holds for each Zalo button type.
const buttonContentPlaceholder = type =>
  ({
    2: t('ZBS_DESIGNER.EDITOR.BUTTON_PHONE'),
    4: t('ZBS_DESIGNER.EDITOR.BUTTON_MINI_APP'),
    7: t('ZBS_DESIGNER.EDITOR.BUTTON_MINI_APP'),
  })[type] || t('ZBS_DESIGNER.EDITOR.BUTTON_CONTENT');
const typeOptions = computed(() => [
  { value: 1, label: t('ZBS_DESIGNER.TYPES.CUSTOM') },
  { value: 3, label: t('ZBS_DESIGNER.TYPES.PAYMENT') },
  { value: 4, label: t('ZBS_DESIGNER.TYPES.VOUCHER') },
  { value: 5, label: t('ZBS_DESIGNER.TYPES.RATING') },
]);
const tagOptions = computed(() =>
  [
    { value: 1, label: t('ZBS_DESIGNER.TAGS.TRANSACTION') },
    { value: 2, label: t('ZBS_DESIGNER.TAGS.CUSTOMER_CARE') },
    { value: 3, label: t('ZBS_DESIGNER.TAGS.PROMOTION') },
  ].filter(tag => TYPE_TAGS[state.templateType].includes(tag.value))
);
// Payment and rating templates take a logo only; ratings allow one paragraph and no table.
const allowsImageHeader = computed(() => [1, 4].includes(state.templateType));
const maxParagraphs = computed(() => (state.templateType === 5 ? 1 : 4));
const allowsTable = computed(() => state.templateType !== 5);

watch(
  () => state.templateType,
  type => {
    if (!TYPE_TAGS[type].includes(state.tag)) [state.tag] = TYPE_TAGS[type];
    if (!allowsImageHeader.value) state.header.type = 'logo';
  }
);
watch(
  () => state.rating.option,
  option => {
    const count = option === 'three_emotions' ? 3 : 5;
    if (state.rating.items.length !== count)
      state.rating.items = ratingItems(count);
  }
);
const imageSlots = computed(() =>
  state.header.type === 'image'
    ? [{ key: 'image', label: t('ZBS_DESIGNER.EDITOR.IMAGE_SLOT') }]
    : [
        { key: 'light', label: t('ZBS_DESIGNER.EDITOR.LOGO_LIGHT') },
        { key: 'dark', label: t('ZBS_DESIGNER.EDITOR.LOGO_DARK') },
      ]
);
const paragraphCount = computed(
  () => state.blocks.filter(block => block.type === 'paragraph').length
);
const hasTable = computed(() =>
  state.blocks.some(block => block.type === 'table')
);

// Parameters are whatever <name> placeholders appear in the title and blocks; their type and
// sample are kept when the text changes.
const typeFields = computed(
  () => ({ 3: state.payment, 4: state.voucher })[state.templateType] || {}
);
const referencedParams = computed(() => {
  const texts = [
    state.title,
    ...state.blocks.flatMap(block =>
      block.type === 'table' ? block.rows.map(row => row.value) : [block.text]
    ),
    ...Object.values(typeFields.value),
  ];
  const names = texts.flatMap(text =>
    [...(text || '').matchAll(PARAM_PATTERN)].map(match => match[1])
  );
  return [...new Set(names)];
});
const requiredParamType = name =>
  FIELD_PARAM_TYPES[
    Object.keys(typeFields.value).find(field =>
      String(typeFields.value[field] || '').includes(`<${name}>`)
    )
  ];
watch(referencedParams, names => {
  state.params = names.map(name => {
    const param = state.params.find(item => item.name === name) || {
      name,
      type: 5,
      sample_value: '',
    };
    return { ...param, type: requiredParamType(name) || param.type };
  });
});

const lengthOutside = (text, min, max) => {
  const length = (text || '').trim().length;
  return length < min || length > max;
};

const isParam = value => /^<[a-zA-Z0-9_]+>$/.test((value || '').trim());

function typeProblems() {
  const list = [];
  const { payment, voucher, rating } = state;
  if (state.templateType === 3) {
    const amount = Number(String(payment.amount).replace(/[.,\s]/g, ''));
    if (
      !payment.bank_code ||
      lengthOutside(payment.account_name, 1, 100) ||
      lengthOutside(payment.bank_account, 1, 100) ||
      (!isParam(payment.amount) && !(amount >= 2000 && amount <= 500000000)) ||
      (payment.note && !isParam(payment.note) && payment.note.length > 90)
    )
      list.push(t('ZBS_DESIGNER.RULES.PAYMENT'));
  }
  if (
    state.templateType === 4 &&
    (lengthOutside(voucher.name, 1, 30) ||
      lengthOutside(voucher.condition, 1, 40) ||
      !voucher.end_date.trim() ||
      (!isParam(voucher.voucher_code) &&
        lengthOutside(voucher.voucher_code, 1, 25)))
  )
    list.push(t('ZBS_DESIGNER.RULES.VOUCHER'));
  if (
    state.templateType === 5 &&
    rating.items.some(
      item =>
        lengthOutside(item.title, 1, 50) ||
        lengthOutside(item.thanks, 1, 100) ||
        lengthOutside(item.description, 1, 200) ||
        (item.question || '').length > 100
    )
  )
    list.push(t('ZBS_DESIGNER.RULES.RATING'));
  if (
    state.templateType === 5 &&
    state.blocks.filter(block => block.type === 'paragraph').length > 1
  )
    list.push(t('ZBS_DESIGNER.RULES.RATING_BODY'));
  return list;
}

// Zalo rejects a submission that breaks these rules, so they are checked before submitting.
const problems = computed(() => {
  const list = [];
  const header = state.header;
  if (lengthOutside(state.name, 10, 60))
    list.push(t('ZBS_DESIGNER.RULES.NAME'));
  if (
    header.type === 'logo'
      ? !header.light?.media_id || !header.dark?.media_id
      : !header.image?.media_id
  )
    list.push(t('ZBS_DESIGNER.RULES.HEADER'));
  if (lengthOutside(state.title, 9, 65))
    list.push(t('ZBS_DESIGNER.RULES.TITLE'));
  state.blocks.forEach(block => {
    if (block.type === 'paragraph' && lengthOutside(block.text, 9, 400))
      list.push(t('ZBS_DESIGNER.RULES.PARAGRAPH'));
    if (block.type === 'table') {
      if (block.rows.length < 2 || block.rows.length > 8)
        list.push(t('ZBS_DESIGNER.RULES.TABLE_ROWS'));
      if (
        block.rows.some(
          row =>
            lengthOutside(row.title, 3, 36) || lengthOutside(row.value, 3, 90)
        )
      )
        list.push(t('ZBS_DESIGNER.RULES.TABLE_CELLS'));
    }
  });
  if (header.type === 'image' && !state.buttons.length)
    list.push(t('ZBS_DESIGNER.RULES.IMAGE_BUTTON'));
  if (
    state.buttons.some(
      button =>
        lengthOutside(button.title, 5, 30) || !(button.content || '').trim()
    )
  )
    list.push(t('ZBS_DESIGNER.RULES.BUTTON'));
  list.push(...typeProblems());
  state.params.forEach(param => {
    const max = PARAM_TYPES.value.find(type => type.value === param.type)?.max;
    const sample = String(param.sample_value || '');
    if (!sample.trim() || sample.length > max)
      list.push(t('ZBS_DESIGNER.RULES.SAMPLE', { name: param.name, max }));
  });
  return [...new Set(list)];
});

const ratingPayload = () => ({
  option: state.rating.option,
  items: state.rating.items.map(item => ({
    ...item,
    answers: item.answers_text
      .split(',')
      .map(answer => answer.trim())
      .filter(Boolean),
  })),
});

const bankName = bin =>
  ZALO_BANK_BINS.find(bank => bank.bin === bin)?.name || '';

const sampleFor = name =>
  state.params.find(param => param.name === name)?.sample_value || `<${name}>`;
const preview = text =>
  (text || '').replace(PARAM_PATTERN, (_, name) => sampleFor(name));

const addBlock = type => {
  state.blocks.push(
    type === 'table'
      ? {
          type,
          rows: [
            { title: '', value: '' },
            { title: '', value: '' },
          ],
        }
      : { type, text: '' }
  );
};
const moveBlock = (index, offset) => {
  const target = index + offset;
  if (target < 0 || target >= state.blocks.length) return;
  const [block] = state.blocks.splice(index, 1);
  state.blocks.splice(target, 0, block);
};
const addButton = () => state.buttons.push({ type: 1, title: '', content: '' });

const readAsDataUrl = file =>
  new Promise(resolve => {
    const reader = new FileReader();
    reader.onload = () => resolve(reader.result);
    reader.readAsDataURL(file);
  });

const imageSize = src =>
  new Promise(resolve => {
    const image = new Image();
    image.onload = () =>
      resolve({ width: image.naturalWidth, height: image.naturalHeight });
    image.src = src;
  });

// Zalo wants a 400x96 PNG logo, or a 16:9 JPG/PNG image, each at most 500 KB.
const uploadImage = async (slot, event) => {
  const file = event.target.files[0];
  event.target.value = '';
  if (!file) return;
  errorMessage.value = '';
  const isLogo = slot !== 'image';
  if (file.size > MAX_IMAGE_BYTES) {
    errorMessage.value = t('ZBS_DESIGNER.RULES.IMAGE_SIZE');
    return;
  }
  const dataUrl = await readAsDataUrl(file);
  const { width, height } = await imageSize(dataUrl);
  const validShape = isLogo
    ? file.type === 'image/png' && width === 400 && height === 96
    : Math.abs(width / height - 16 / 9) < 0.02;
  if (!validShape) {
    errorMessage.value = isLogo
      ? t('ZBS_DESIGNER.RULES.LOGO_SHAPE')
      : t('ZBS_DESIGNER.RULES.IMAGE_SHAPE');
    return;
  }
  uploadingSlot.value = slot;
  try {
    const { data } = await ZbsTemplateDesignsAPI.uploadImage(inboxId, file);
    state.header[slot] = { media_id: data.media_id, preview: dataUrl };
  } catch (error) {
    errorMessage.value =
      error?.response?.data?.error || t('ZBS_DESIGNER.EDITOR.UPLOAD_ERROR');
  } finally {
    uploadingSlot.value = '';
  }
};

const payload = () => ({
  name: state.name,
  tag: state.tag,
  template_type: state.templateType,
  note: state.note,
  layout: {
    header: state.header,
    title: state.title,
    blocks: state.blocks,
    buttons: state.buttons,
    ...(state.templateType === 3 && { payment: state.payment }),
    ...(state.templateType === 4 && { voucher: state.voucher }),
    ...(state.templateType === 5 && { rating: ratingPayload() }),
  },
  params: state.params,
});

const responseError = error =>
  error?.response?.data?.error ||
  error?.response?.data?.message ||
  t('ZBS_DESIGNER.EDITOR.SAVE_ERROR');

const save = async () => {
  const { data } = designId.value
    ? await ZbsTemplateDesignsAPI.update(inboxId, designId.value, payload())
    : await ZbsTemplateDesignsAPI.create(inboxId, payload());
  if (!designId.value) {
    router.replace({
      name: 'campaigns_zbs_template_edit',
      params: { inboxId, designId: data.id },
    });
  }
  designId.value = data.id;
  return data;
};

const saveDraft = async () => {
  isSaving.value = true;
  errorMessage.value = '';
  try {
    await save();
    useAlert(t('ZBS_DESIGNER.EDITOR.SAVED'));
  } catch (error) {
    errorMessage.value = responseError(error);
  } finally {
    isSaving.value = false;
  }
};

const submit = async () => {
  showProblems.value = true;
  if (problems.value.length) return;
  isSaving.value = true;
  errorMessage.value = '';
  try {
    await save();
    await ZbsTemplateDesignsAPI.submit(inboxId, designId.value);
    useAlert(t('ZBS_DESIGNER.EDITOR.SUBMITTED'));
    router.push({ name: 'campaigns_zbs_templates' });
  } catch (error) {
    errorMessage.value = responseError(error);
  } finally {
    isSaving.value = false;
  }
};

onMounted(async () => {
  if (!designId.value) return;
  const { data } = await ZbsTemplateDesignsAPI.show(inboxId, designId.value);
  const layout = data.layout || {};
  Object.assign(state, {
    name: data.name,
    templateType: data.template_type,
    tag: data.tag,
    note: data.note || '',
    status: data.status,
    rejectionReason: data.rejection_reason || '',
    header: { ...state.header, ...layout.header },
    title: layout.title || '',
    blocks: layout.blocks || [],
    buttons: layout.buttons || [],
    payment: { ...state.payment, ...layout.payment },
    voucher: { ...state.voucher, ...layout.voucher },
    rating: layout.rating || state.rating,
  });
  state.params = data.params || [];
});
</script>

<template>
  <section class="flex flex-col w-full h-full overflow-hidden bg-n-surface-1">
    <header class="px-6">
      <div
        class="flex flex-wrap items-center justify-between w-full max-w-6xl gap-3 py-5 mx-auto"
      >
        <span class="text-heading-1 text-n-slate-12">
          {{
            designId
              ? t('ZBS_DESIGNER.EDITOR.EDIT_TITLE')
              : t('ZBS_DESIGNER.EDITOR.NEW_TITLE')
          }}
        </span>
        <div v-if="isEditable" class="flex items-center gap-2">
          <Button
            :label="t('ZBS_DESIGNER.EDITOR.SAVE_DRAFT')"
            size="sm"
            slate
            faded
            :is-loading="isSaving"
            :disabled="!state.name"
            @click="saveDraft"
          />
          <Button
            :label="t('ZBS_DESIGNER.EDITOR.SUBMIT')"
            size="sm"
            :is-loading="isSaving"
            @click="submit"
          />
        </div>
      </div>
    </header>
    <main class="flex-1 px-6 overflow-y-auto">
      <div
        class="grid w-full max-w-6xl grid-cols-1 gap-6 py-4 mx-auto lg:grid-cols-[minmax(0,1fr)_20rem]"
      >
        <fieldset :disabled="!isEditable" class="flex flex-col min-w-0 gap-4">
          <p
            v-if="state.status === 'rejected' && state.rejectionReason"
            class="mb-0 text-sm text-n-ruby-11"
          >
            {{
              t('ZBS_DESIGNER.LIST.REJECTED_REASON', {
                reason: state.rejectionReason,
              })
            }}
          </p>
          <p v-if="errorMessage" class="mb-0 text-sm text-n-ruby-11">
            {{ errorMessage }}
          </p>
          <ul
            v-if="showProblems && problems.length"
            class="flex flex-col gap-1 p-3 mb-0 text-sm list-disc list-inside rounded-xl bg-n-ruby-2 text-n-ruby-11"
          >
            <li v-for="problem in problems" :key="problem">{{ problem }}</li>
          </ul>
          <p class="mb-0 text-xs text-n-slate-11">
            {{ t('ZBS_DESIGNER.EDITOR.HINT') }}
          </p>

          <Input v-model="state.name" :label="t('ZBS_DESIGNER.EDITOR.NAME')" />
          <div class="flex flex-col gap-1">
            <span class="text-sm font-medium text-n-slate-12">
              {{ t('ZBS_DESIGNER.EDITOR.TEMPLATE_KIND') }}
            </span>
            <Select v-model="state.templateType" :options="typeOptions" />
          </div>
          <div class="flex flex-col gap-1">
            <span class="text-sm font-medium text-n-slate-12">
              {{ t('ZBS_DESIGNER.EDITOR.TAG') }}
            </span>
            <Select v-model="state.tag" :options="tagOptions" />
          </div>

          <div class="flex flex-col gap-2">
            <span class="text-sm font-medium text-n-slate-12">
              {{ t('ZBS_DESIGNER.EDITOR.HEADER') }}
            </span>
            <div class="flex gap-2">
              <Button
                :label="t('ZBS_DESIGNER.EDITOR.HEADER_LOGO')"
                size="xs"
                :slate="state.header.type !== 'logo'"
                :faded="state.header.type !== 'logo'"
                @click="state.header.type = 'logo'"
              />
              <Button
                v-if="allowsImageHeader"
                :label="t('ZBS_DESIGNER.EDITOR.HEADER_IMAGE')"
                size="xs"
                :slate="state.header.type !== 'image'"
                :faded="state.header.type !== 'image'"
                @click="state.header.type = 'image'"
              />
            </div>
            <div class="flex flex-wrap gap-3">
              <label
                v-for="slot in imageSlots"
                :key="slot.key"
                class="flex flex-col items-center justify-center w-48 gap-1 p-2 text-xs border border-dashed cursor-pointer h-28 rounded-xl border-n-strong text-n-slate-11"
              >
                <img
                  v-if="state.header[slot.key]?.preview"
                  :src="state.header[slot.key].preview"
                  :alt="slot.label"
                  class="object-contain max-h-16"
                />
                <span>{{ slot.label }}</span>
                <span v-if="uploadingSlot === slot.key">
                  {{ t('ZBS_DESIGNER.EDITOR.UPLOADING') }}
                </span>
                <input
                  type="file"
                  accept="image/png,image/jpeg"
                  class="hidden"
                  @change="uploadImage(slot.key, $event)"
                />
              </label>
            </div>
          </div>

          <Input
            v-model="state.title"
            :label="t('ZBS_DESIGNER.BLOCK_TYPES.TITLE')"
          />

          <div class="flex flex-col gap-3">
            <span class="text-sm font-medium text-n-slate-12">
              {{ t('ZBS_DESIGNER.EDITOR.BLOCKS') }}
            </span>
            <div
              v-for="(block, index) in state.blocks"
              :key="index"
              class="flex flex-col gap-2 p-3 border rounded-xl border-n-weak"
            >
              <div class="flex items-center justify-between gap-2">
                <span class="text-xs font-medium text-n-slate-11">
                  {{
                    block.type === 'table'
                      ? t('ZBS_DESIGNER.BLOCK_TYPES.TABLE')
                      : t('ZBS_DESIGNER.BLOCK_TYPES.PARAGRAPH')
                  }}
                </span>
                <div v-if="isEditable" class="flex gap-1">
                  <Button
                    icon="i-lucide-arrow-up"
                    size="xs"
                    slate
                    faded
                    @click="moveBlock(index, -1)"
                  />
                  <Button
                    icon="i-lucide-arrow-down"
                    size="xs"
                    slate
                    faded
                    @click="moveBlock(index, 1)"
                  />
                  <Button
                    icon="i-lucide-trash"
                    size="xs"
                    ruby
                    faded
                    @click="state.blocks.splice(index, 1)"
                  />
                </div>
              </div>
              <TextArea
                v-if="block.type === 'paragraph'"
                v-model="block.text"
                :max-length="400"
                show-character-count
              />
              <template v-else>
                <div
                  v-for="(row, rowIndex) in block.rows"
                  :key="rowIndex"
                  class="flex items-center gap-2"
                >
                  <Input
                    v-model="row.title"
                    size="sm"
                    class="flex-1"
                    :placeholder="t('ZBS_DESIGNER.EDITOR.ROW_TITLE')"
                  />
                  <Input
                    v-model="row.value"
                    size="sm"
                    class="flex-1"
                    :placeholder="t('ZBS_DESIGNER.EDITOR.ROW_VALUE')"
                  />
                  <Button
                    v-if="isEditable"
                    icon="i-lucide-x"
                    size="xs"
                    slate
                    faded
                    @click="block.rows.splice(rowIndex, 1)"
                  />
                </div>
                <Button
                  v-if="isEditable && block.rows.length < 8"
                  :label="t('ZBS_DESIGNER.EDITOR.ADD_ROW')"
                  icon="i-lucide-plus"
                  size="xs"
                  slate
                  faded
                  class="self-start"
                  @click="block.rows.push({ title: '', value: '' })"
                />
              </template>
            </div>
            <div v-if="isEditable" class="flex flex-wrap gap-2">
              <Button
                v-if="paragraphCount < maxParagraphs"
                :label="t('ZBS_DESIGNER.BLOCK_TYPES.PARAGRAPH')"
                icon="i-lucide-plus"
                size="xs"
                slate
                faded
                @click="addBlock('paragraph')"
              />
              <Button
                v-if="allowsTable && !hasTable"
                :label="t('ZBS_DESIGNER.BLOCK_TYPES.TABLE')"
                icon="i-lucide-plus"
                size="xs"
                slate
                faded
                @click="addBlock('table')"
              />
            </div>
          </div>

          <ZbsTemplateTypeFields
            v-model:payment="state.payment"
            v-model:voucher="state.voucher"
            v-model:rating="state.rating"
            :template-type="state.templateType"
          />

          <div class="flex flex-col gap-3">
            <span class="text-sm font-medium text-n-slate-12">
              {{ t('ZBS_DESIGNER.EDITOR.BUTTONS') }}
            </span>
            <div
              v-for="(button, index) in state.buttons"
              :key="index"
              class="flex flex-wrap items-center gap-2"
            >
              <Select v-model="button.type" :options="buttonTypeOptions" />
              <Input
                v-model="button.title"
                size="sm"
                class="flex-1"
                :placeholder="t('ZBS_DESIGNER.EDITOR.BUTTON_TITLE')"
              />
              <Input
                v-model="button.content"
                size="sm"
                class="flex-1"
                :placeholder="buttonContentPlaceholder(button.type)"
              />
              <Button
                v-if="isEditable"
                icon="i-lucide-x"
                size="xs"
                slate
                faded
                @click="state.buttons.splice(index, 1)"
              />
            </div>
            <Button
              v-if="isEditable && state.buttons.length < MAX_BUTTONS"
              :label="t('ZBS_DESIGNER.EDITOR.ADD_BUTTON')"
              icon="i-lucide-plus"
              size="xs"
              slate
              faded
              class="self-start"
              @click="addButton"
            />
          </div>

          <div v-if="state.params.length" class="flex flex-col gap-3">
            <span class="text-sm font-medium text-n-slate-12">
              {{ t('ZBS_DESIGNER.EDITOR.PARAMS') }}
            </span>
            <div
              v-for="param in state.params"
              :key="param.name"
              class="flex flex-wrap items-center gap-2"
            >
              <code class="text-sm text-n-slate-12">{{
                `<${param.name}>`
              }}</code>
              <Select v-model="param.type" :options="paramTypeOptions" />
              <Input
                v-model="param.sample_value"
                size="sm"
                class="flex-1"
                :placeholder="t('ZBS_DESIGNER.EDITOR.SAMPLE_VALUE')"
              />
            </div>
          </div>

          <TextArea
            v-model="state.note"
            :label="t('ZBS_DESIGNER.EDITOR.NOTE')"
            :max-length="400"
          />
        </fieldset>

        <aside class="flex justify-center lg:sticky lg:top-0 lg:self-start">
          <div
            class="w-full max-w-xs p-3 border rounded-3xl border-n-strong bg-n-alpha-1"
          >
            <p class="mb-2 text-xs text-center text-n-slate-11">
              {{ t('ZBS_DESIGNER.EDITOR.PREVIEW') }}
            </p>
            <div
              class="flex flex-col gap-2 p-3 text-sm border rounded-xl border-n-weak bg-n-solid-1 text-n-slate-12"
            >
              <img
                v-if="
                  state.header.type === 'logo' && state.header.light?.preview
                "
                :src="state.header.light.preview"
                :alt="t('ZBS_DESIGNER.EDITOR.LOGO_LIGHT')"
                class="object-contain h-6 self-start"
              />
              <img
                v-if="
                  state.header.type === 'image' && state.header.image?.preview
                "
                :src="state.header.image.preview"
                :alt="t('ZBS_DESIGNER.EDITOR.IMAGE_SLOT')"
                class="w-full rounded-lg"
              />
              <p class="mb-0 font-medium">{{ preview(state.title) }}</p>
              <template v-for="(block, index) in state.blocks" :key="index">
                <p
                  v-if="block.type === 'paragraph'"
                  class="mb-0 whitespace-pre-line"
                >
                  {{ preview(block.text) }}
                </p>
                <div
                  v-else
                  class="flex flex-col gap-1 pt-2 border-t border-n-weak"
                >
                  <div
                    v-for="(row, rowIndex) in block.rows"
                    :key="rowIndex"
                    class="flex justify-between gap-3"
                  >
                    <span class="text-n-slate-11">{{ row.title }}</span>
                    <span class="text-end">{{ preview(row.value) }}</span>
                  </div>
                </div>
              </template>
              <div
                v-if="state.templateType === 3"
                class="flex flex-col gap-1 p-2 rounded-lg bg-n-alpha-2"
              >
                <span class="text-xs text-n-slate-11">
                  {{ bankName(state.payment.bank_code) }}
                </span>
                <span>{{ state.payment.account_name }}</span>
                <span>{{ state.payment.bank_account }}</span>
                <span class="font-medium">
                  {{ preview(String(state.payment.amount || '')) }}
                </span>
              </div>
              <div
                v-else-if="state.templateType === 4"
                class="flex flex-col gap-1 p-2 border border-dashed rounded-lg border-n-strong"
              >
                <span class="font-medium">{{ state.voucher.name }}</span>
                <span class="text-xs text-n-slate-11">
                  {{ state.voucher.condition }}
                </span>
                <span>{{ preview(state.voucher.voucher_code) }}</span>
                <span class="text-xs text-n-slate-11">
                  {{ preview(state.voucher.end_date) }}
                </span>
              </div>
              <div
                v-else-if="state.templateType === 5"
                class="flex justify-center gap-2 py-2 text-lg text-n-amber-9"
              >
                <span
                  v-for="item in state.rating.items"
                  :key="item.rate"
                  class="i-lucide-star"
                />
              </div>
              <span
                v-if="state.templateType === 3"
                class="py-1 text-center rounded-lg bg-n-alpha-2"
              >
                {{ t('ZBS_DESIGNER.PAYMENT.FIXED_BUTTON') }}
              </span>
              <div v-if="state.buttons.length" class="flex flex-col gap-1 pt-1">
                <span
                  v-for="(button, index) in state.buttons"
                  :key="index"
                  class="py-1 text-center rounded-lg bg-n-alpha-2"
                >
                  {{ button.title || t('ZBS_DESIGNER.EDITOR.BUTTON_TITLE') }}
                </span>
              </div>
            </div>
          </div>
        </aside>
      </div>
    </main>
  </section>
</template>
