# DII Library — Book Registration and Barcode Workflow

## The three identifiers

| Field | What it identifies | Example | Required? |
|---|---|---|---|
| ISBN-10 / ISBN-13 | The publisher's particular edition of a book. The same edition can have the same ISBN in every library. | 9780136042594 | No |
| DII Library Book Code | The catalogue record/title edition inside this library. DII generates a unique code if staff leave it blank. | DII-26-A4F92C | Yes after save (automatic) |
| Physical Copy Barcode | One actual physical copy on the shelf. Every copy receives a different Code 128 barcode. | DII-26-A4F92C-001 | Generated automatically |

An ISBN is not a library barcode. A library book code is not an ISBN. A barcode label identifies one copy, not all copies of a title.

## Add a new book

1. Find the ISBN printed on the book's copyright page or back cover. Enter it or scan its barcode. ISBN lookup can fill title, author, page count, description and cover when a catalogue provider has a matching record. ISBN is optional; older books may not have one.
2. Check the filled-in details and correct them if needed. Title and author are required.
3. Leave the DII Library Book Code blank for automatic assignment, or enter a unique library code if your library already has an accession-number convention. The backend checks uniqueness.
4. Enter the number of physical copies being added and save.
5. DII assigns one individual copy ID to each copy. For example, if the library code is DII-26-A4F92C and there are three copies, the copy IDs are DII-26-A4F92C-001, DII-26-A4F92C-002, and DII-26-A4F92C-003.
6. Open Copy barcodes in Manage Books to see the actual Code 128 labels and each copy's status. Apply the matching label to each physical copy.

## How circulation uses the barcode

When a librarian scans a physical copy's Code 128 label, the application looks up that exact copy ID. The matching catalogue record supplies the title and copy status. Borrow/return transactions change the status of the individual copy; the book's available-copy count is derived from the available copy records.

## Editing the copy quantity

- Increasing the quantity creates new, unique copy IDs; existing labels remain valid.
- Decreasing the quantity removes available copies first. The application refuses to reduce the total below the number of copies currently on loan or otherwise unavailable.
- Once copy barcodes have been created, the DII Library Book Code is locked. Changing it would invalidate labels already attached to physical books. Create a new catalogue record if the library code truly needs to change.

## ISBN validation

The form accepts ISBN-10 and ISBN-13, including common spaces and hyphens. The server normalizes the value and checks the ISBN check digit. An invalid ISBN is rejected; a missing ISBN is allowed. ISBN lookup is a metadata convenience, not a requirement for cataloguing.

## PDF reader

The in-app reader requests PDFs through the authenticated DII API proxy, not directly from the third-party PDF host. The proxy validates public HTTPS hosts, forwards HTTP byte-range requests, streams the response instead of buffering the entire file, and supports PDFs up to 100 MB. This avoids browser CORS restrictions and allows the PDF viewer to load pages progressively. The external host must still make the PDF publicly accessible and support normal PDF byte-range responses.
