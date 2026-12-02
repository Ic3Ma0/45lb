# 任务管理：GitHub Issues

45 LB 的任务与需求记录在 `Ic3Ma0/45lb` 的 GitHub Issues。使用 `gh` 操作。每次会话首次建单前，用 `gh repo view --json nameWithOwner` 核对仓库；若不是上述仓库，先向用户确认。仓库是公开的，勿将私人训练数据或凭据写入 Issue。

| 操作 | 命令 |
| --- | --- |
| 发布任务或需求 | `gh issue create --title "标题" --body-file <正文文件>` |
| 读取任务与讨论 | `gh issue view <编号> --json number,title,body,labels,comments` |
| 查看待处理任务 | `gh issue list --state open`；按需加 `--label` 筛选 |
| 分类 | `gh issue edit <编号> --add-label <标签>` 或 `--remove-label <标签>`，名称见[分类标签](triage-labels.md) |
| 关闭任务 | 先用 `gh issue comment` 说明结果，再用 `gh issue close` 关闭 |

拆分任务时优先使用 GitHub 子 Issue；阻塞关系使用原生依赖。若不支持，在子任务正文写 `Part of #编号` 或 `Blocked by: #编号`。

**PRs as a request surface: no.**
