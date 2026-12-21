"""Request and response contracts. Model output is validated against these."""

from datetime import date, datetime
from typing import Annotated, Literal, Union

from pydantic import BaseModel, BeforeValidator, Field


def _blank_to_none(value: object) -> object:
    return None if isinstance(value, str) and not value.strip() else value


Text = Annotated[str | None, BeforeValidator(_blank_to_none)]
Day = Annotated[date | None, BeforeValidator(_blank_to_none)]
Moment = Annotated[datetime | None, BeforeValidator(_blank_to_none)]
Priority = Literal["low", "normal", "high"]
Status = Literal["pending", "completed"]


class Changes(BaseModel):
    title: Text = Field(default=None, max_length=200)
    description: Text = Field(default=None, max_length=2000)
    status: Status | None = None
    priority: Priority | None = None
    category: Text = None
    dueDate: Day = None
    scheduledAt: Moment = None


class NewTask(Changes):
    title: str = Field(min_length=1, max_length=200)


class CreateTask(BaseModel):
    type: Literal["create_task"]
    task: NewTask


class UpdateTask(BaseModel):
    type: Literal["update_task"]
    taskId: str
    changes: Changes


class CompleteTask(BaseModel):
    type: Literal["complete_task"]
    taskId: str


class DeleteTask(BaseModel):
    type: Literal["delete_task"]
    taskId: str


class DeleteAllTasks(BaseModel):
    type: Literal["delete_all_tasks"]


class RescheduleTask(BaseModel):
    type: Literal["reschedule_task"]
    taskId: str
    dueDate: Day = None
    scheduledAt: Moment = None


Operation = Annotated[
    Union[CreateTask, UpdateTask, CompleteTask, RescheduleTask, DeleteTask, DeleteAllTasks],
    Field(discriminator="type"),
]


class Proposal(BaseModel):
    message: str = ""
    operations: list[Operation] = Field(max_length=200)


class TaskContext(BaseModel):
    id: str
    title: str
    status: Status
    priority: Priority
    category: str | None = None
    dueDate: str | None = None
    scheduledAt: str | None = None


class HistoryMessage(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(max_length=8000)


class InterpretRequest(BaseModel):
    text: str = Field(min_length=1, max_length=8000)
    today: date


class ChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=8000)
    today: date
    tasks: list[TaskContext] = Field(default_factory=list, max_length=200)
    history: list[HistoryMessage] = Field(default_factory=list, max_length=12)
