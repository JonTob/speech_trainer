from fastapi import APIRouter
from pydantic import BaseModel

router = APIRouter(prefix="/topics", tags=["topics"])


class TopicResponse(BaseModel):
    title: str
    category: str


TOPICS = (
    TopicResponse(
        title="Eine kleine Entscheidung, die viel verändert hat", category="Geschichten"
    ),
    TopicResponse(
        title="Was bedeutet für dich ein guter erster Eindruck?", category="Alltag"
    ),
    TopicResponse(
        title="Eine Fähigkeit, die jede Person lernen sollte", category="Meinungen"
    ),
    TopicResponse(
        title="Beschreibe einen Ort, an dem du gern zur Ruhe kommst",
        category="Geschichten",
    ),
    TopicResponse(title="Sollte es eine Vier-Tage-Woche geben?", category="Debatte"),
    TopicResponse(
        title="Ein Gegenstand, den du niemals weggeben würdest", category="Geschichten"
    ),
    TopicResponse(
        title="Was macht Zusammenarbeit wirklich erfolgreich?", category="Arbeit"
    ),
    TopicResponse(title="Erkläre eine Gewohnheit, die dir guttut", category="Alltag"),
    TopicResponse(
        title="Welche Erfindung hat unseren Alltag am meisten verändert?",
        category="Meinungen",
    ),
    TopicResponse(
        title="Wie sieht ein idealer freier Tag für dich aus?", category="Alltag"
    ),
    TopicResponse(
        title="Was hast du durch einen Fehler gelernt?", category="Geschichten"
    ),
    TopicResponse(
        title="Sollten Städte mehr Platz für Menschen statt Autos schaffen?",
        category="Debatte",
    ),
    TopicResponse(
        title="Erkläre ein Thema, für das du dich begeisterst", category="Meinungen"
    ),
    TopicResponse(
        title="Welche drei Dinge machen einen Ort zu einem Zuhause?",
        category="Geschichten",
    ),
    TopicResponse(
        title="Was bedeutet Erfolg unabhängig von Geld?", category="Meinungen"
    ),
    TopicResponse(
        title="Überzeuge uns von deinem liebsten Buch oder Film", category="Überzeugen"
    ),
)


@router.get("")
def list_topics() -> tuple[TopicResponse, ...]:
    return TOPICS
