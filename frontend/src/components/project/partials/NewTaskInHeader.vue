<template>
	<div class="new-task-in-header">
		<!-- Button view (shown when no task is being created) -->
		<XButton
			v-if="!showInput"
			:shadow="false"
			variant="secondary"
			icon="plus"
			class="is-fullwidth has-no-shadow"
			@click="toggleShowInput"
		>
			{{ $t('project.kanban.addTask') }}
		</XButton>

		<!-- Input view (shown when creating a task) -->
		<div
			v-else
			class="new-task-input-area"
		>
			<input
				ref="taskInputRef"
				v-model="taskText"
				v-focus.always
				class="input"
				:placeholder="$t('project.kanban.addTaskPlaceholder')"
				type="text"
				:disabled="loading"
				@keyup.enter="addTask"
				@keyup.esc="toggleShowInput"
			>
		</div>
	</div>
</template>

<script setup lang="ts">
import { ref, nextTick } from 'vue'
import { useRouter } from 'vue-router'
import { useKanbanStore } from '@/stores/kanban'
import { useTaskStore } from '@/stores/tasks'
import { PERMISSIONS as Permissions } from '@/constants/permissions'
import { useBaseStore } from '@/stores/base'

const props = defineProps<{
	projectId: number,
	viewId?: number,
}>()

const canCreateTasks = ref(props.projectId > 0)

const kanbanStore = useKanbanStore()
const taskStore = useTaskStore()
const baseStore = useBaseStore()
const router = useRouter()

const showInput = ref(false)
const taskText = ref('')
const loading = ref(false)
const newTaskError = ref<number | null>(null)
const taskInputRef = ref<HTMLInputElement | null>(null)

function toggleShowInput() {
	if (loading.value) return
	showInput.value = !showInput.value
	if (!showInput.value) {
		taskText.value = ''
		newTaskError.value = null
	} else {
		nextTick(() => {
			taskInputRef.value?.focus()
		})
	}
}

async function addTask() {
	const firstBucket = kanbanStore.buckets[0]
	if (!firstBucket) return

	if (taskText.value === '') {
		newTaskError.value = firstBucket.id
		return
	}
	newTaskError.value = null
	loading.value = true

	try {
		const task = await taskStore.createNewTask({
			title: taskText.value,
			bucketId: firstBucket.id,
			projectId: props.projectId,
		})
		taskText.value = ''
		kanbanStore.addTaskToBucket(task)
		router.push({
			name: 'task.detail',
			params: {id: task.id},
			state: {backdropView: router.currentRoute.value.fullPath},
		})
	} finally {
		loading.value = false
	}
}
</script>

<style lang="scss" scoped>
.new-task-in-header {
	min-width: 160px;
}

.new-task-input-area {
	min-width: 200px;
	max-width: 300px;
}
</style>
