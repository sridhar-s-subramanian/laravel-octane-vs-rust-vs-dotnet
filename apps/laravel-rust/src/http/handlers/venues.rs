use laravel::cache;
use laravel::prelude::*;
use laravel::time::civil::Date;

use crate::models::{Slot, Venue};

/// GET /api/v1/venues/{venue}: cached in Redis for 60 seconds.
pub async fn show(Params(id): Params<i64>) -> laravel::Result<Json<Venue>> {
    let venue: Venue = cache::remember(&format!("venue:{id}"), 60.seconds(), async || {
        Venue::find_or_fail(id).await
    })
    .await?;

    Ok(Json(venue))
}

#[laravel::query]
pub struct SlotFilters {
    #[validate(required)]
    date: Date,
}

/// GET /api/v1/venues/{venue}/slots?date=YYYY-MM-DD
pub async fn slots(
    Params(id): Params<i64>,
    Query(filters): Query<SlotFilters>,
) -> laravel::Result<Json<Vec<Slot>>> {
    let start = filters.date.at(0, 0, 0, 0).in_tz("UTC")?.timestamp();
    let end = start.plus(1.days());

    let slots = Slot::query()
        .filter(Slot::venue_id.eq(id))
        .filter(Slot::starts_at.ge(start))
        .filter(Slot::starts_at.lt(end))
        .order_by(Slot::starts_at.asc())
        .get()
        .await?;

    Ok(Json(slots))
}
