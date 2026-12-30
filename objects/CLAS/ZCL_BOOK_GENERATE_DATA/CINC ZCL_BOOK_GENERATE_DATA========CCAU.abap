*"* use this source file for your ABAP unit test classes
*----------------------------------------------------------------------*
* ABAP Unit tests for ZCL_BOOK_GENERATE_DATA
* Table ZBOOK_A is replaced by an Open SQL test double, so the DELETE
* and INSERT in the class never touch real data.
* Also used to try out the ABAP Unit step in ReleaseOwl.
*----------------------------------------------------------------------*
CLASS ltc_generate_data DEFINITION FINAL
  FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    TYPES tt_books TYPE STANDARD TABLE OF zbook_a WITH EMPTY KEY.

    CLASS-DATA sql_env TYPE REF TO if_osql_test_environment.

    DATA cut TYPE REF TO zcl_book_generate_data.
    DATA out TYPE REF TO if_oo_adt_classrun_out.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.

    "! Runs the generator and returns the content of the ZBOOK_A double
    METHODS run_generator
      RETURNING VALUE(r_books) TYPE tt_books.

    METHODS inserts_all_books          FOR TESTING.
    METHODS uuids_filled_and_unique    FOR TESTING.
    METHODS admin_fields_filled        FOR TESTING.
    METHODS mandatory_fields_filled    FOR TESTING.
    METHODS prices_have_currency       FOR TESTING.
    METHODS status_is_valid            FOR TESTING.
    METHODS existing_book_1_replaced   FOR TESTING.
    METHODS other_books_are_kept       FOR TESTING.
ENDCLASS.


CLASS ltc_generate_data IMPLEMENTATION.

  METHOD class_setup.
    sql_env = cl_osql_test_environment=>create( i_dependency_list = VALUE #( ( 'ZBOOK_A' ) ) ).
  ENDMETHOD.

  METHOD class_teardown.
    sql_env->destroy( ).
  ENDMETHOD.

  METHOD setup.
    sql_env->clear_doubles( ).
    out ?= cl_abap_testdouble=>create( 'IF_OO_ADT_CLASSRUN_OUT' ).
    cut = NEW #( ).
  ENDMETHOD.

  METHOD run_generator.
    cut->if_oo_adt_classrun~main( out ).
    " The condition matches every row, including an initial Book ID
    SELECT FROM zbook_a
      FIELDS *
      WHERE book_id >= '00000000'
      INTO TABLE @r_books.
  ENDMETHOD.

  METHOD inserts_all_books.
    DATA(books) = run_generator( ).

    cl_abap_unit_assert=>assert_equals( act = lines( books ) exp = 8
                                        msg = 'All 8 demo books must be inserted' ).
  ENDMETHOD.

  METHOD uuids_filled_and_unique.
    DATA(books) = run_generator( ).
    DATA(total) = lines( books ).
    cl_abap_unit_assert=>assert_not_initial( books ).

    LOOP AT books INTO DATA(book).
      cl_abap_unit_assert=>assert_not_initial( act = book-book_uuid msg = 'UUID must be filled' ).
    ENDLOOP.

    SORT books BY book_uuid.
    DELETE ADJACENT DUPLICATES FROM books COMPARING book_uuid.
    cl_abap_unit_assert=>assert_equals( act = lines( books ) exp = total msg = 'UUIDs must be unique' ).
  ENDMETHOD.

  METHOD admin_fields_filled.
    DATA(books) = run_generator( ).
    cl_abap_unit_assert=>assert_not_initial( books ).

    LOOP AT books INTO DATA(book).
      cl_abap_unit_assert=>assert_not_initial( act = book-local_created_by      msg = 'Created by' ).
      cl_abap_unit_assert=>assert_not_initial( act = book-local_created_at      msg = 'Created at' ).
      cl_abap_unit_assert=>assert_not_initial( act = book-local_last_changed_by msg = 'Local changed by' ).
      cl_abap_unit_assert=>assert_not_initial( act = book-local_last_changed_at msg = 'Local changed at' ).
      cl_abap_unit_assert=>assert_not_initial( act = book-last_changed_at       msg = 'Last changed at' ).
    ENDLOOP.
  ENDMETHOD.

  METHOD mandatory_fields_filled.
    " Title and Author are mandatory in behavior definition ZR_BOOK
    DATA(books) = run_generator( ).
    cl_abap_unit_assert=>assert_not_initial( books ).

    LOOP AT books INTO DATA(book).
      cl_abap_unit_assert=>assert_not_initial( act = book-book_id msg = 'Book ID must be filled' ).
      cl_abap_unit_assert=>assert_not_initial( act = book-title   msg = 'Title must be filled' ).
      cl_abap_unit_assert=>assert_not_initial( act = book-author  msg = 'Author must be filled' ).
    ENDLOOP.
  ENDMETHOD.

  METHOD prices_have_currency.
    " Same rule as validation validatePrice in ZR_BOOK
    DATA(books) = run_generator( ).
    cl_abap_unit_assert=>assert_not_initial( books ).

    LOOP AT books INTO DATA(book).
      cl_abap_unit_assert=>assert_true( act = xsdbool( book-price > 0 ) msg = 'Price must be positive' ).
      cl_abap_unit_assert=>assert_not_initial( act = book-currency_code msg = 'Currency must be filled' ).
    ENDLOOP.
  ENDMETHOD.

  METHOD status_is_valid.
    DATA(books) = run_generator( ).
    cl_abap_unit_assert=>assert_not_initial( books ).

    LOOP AT books INTO DATA(book).
      cl_abap_unit_assert=>assert_true( act = xsdbool( book-status = 'A' OR book-status = 'B' )
                                        msg = 'Status must be A (available) or B (borrowed)' ).
    ENDLOOP.
  ENDMETHOD.

  METHOD existing_book_1_replaced.
    DATA db_rows TYPE tt_books.
    db_rows = VALUE #( ( book_uuid = CONV sysuuid_x16( 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA01' )
                         book_id   = '00000001'
                         title     = 'Old title' ) ).
    sql_env->insert_test_data( db_rows ).

    DATA(books) = run_generator( ).

    cl_abap_unit_assert=>assert_false( act = xsdbool( line_exists( books[ title = 'Old title' ] ) )
                                       msg = 'The old book 1 must be deleted' ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( line_exists( books[ book_id = '00000001' ] ) )
                                      msg = 'A new book 1 must be inserted' ).
  ENDMETHOD.

  METHOD other_books_are_kept.
    DATA db_rows TYPE tt_books.
    db_rows = VALUE #( ( book_uuid = CONV sysuuid_x16( 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAA02' )
                         book_id   = '00000099'
                         title     = 'Keep me' ) ).
    sql_env->insert_test_data( db_rows ).

    DATA(books) = run_generator( ).

    cl_abap_unit_assert=>assert_true( act = xsdbool( line_exists( books[ title = 'Keep me' ] ) )
                                      msg = 'Books other than book 1 must not be deleted' ).
  ENDMETHOD.

ENDCLASS.
