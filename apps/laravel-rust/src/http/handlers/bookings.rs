use laravel::http::Created;
use laravel::model::create;
use laravel::pagination::Paginator;
use laravel::db;
use laravel::prelude::*;

use crate::models::{Booking, Slot, User};

/// GET /api/v1/me/bookings: the user's bookings, newest first, 20 a page.
pub async fn index(
    Authenticated(user): Authenticated<User>,
) -> laravel::Result<Json<Paginator<Booking>>> {
    let bookings = Booking::query()
        .filter(Booking::user_id.eq(user.id))
        .with(Booking::slot)
        .order_by(Booking::id.desc())
        .paginate(20)
        .await?;

    Ok(Json(bookings))
}

#[laravel::input]
#[validate(authenticated)]
pub struct StoreBooking {
    #[validate(required, min_value(1))]
    slot_id: i64,
    #[validate(required, min_value(1), max_value(8))]
    guests: i32,
}

/// POST /api/v1/bookings: locks the slot, checks capacity, books it.
pub async fn store(
    Authenticated(user): Authenticated<User>,
    Valid(input): Valid<StoreBooking>,
) -> laravel::Result<Created<Booking>> {
    let booking = db::transaction(async |_| {
        let slot = Slot::query()
            .filter(Slot::id.eq(input.slot_id))
            .lock_for_update()
            .first_or_fail()
            .await?;

        if slot.booked + input.guests > slot.capacity {
            return Err(laravel::abort_with(409, "This slot is full."));
        }

        Slot::query()
            .filter(Slot::id.eq(slot.id))
            .increment(Slot::booked, input.guests)
            .await?;

        create!(Booking {
            user_id: user.id,
            slot_id: slot.id,
            guests: input.guests,
            status: "confirmed",
        })
        .await
    })
    .await?;

    Ok(Created(booking))
}
