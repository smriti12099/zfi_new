CLASS zcl_fi_tds_report DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
      INTERFACES if_rap_query_provider.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS ZCL_FI_TDS_REPORT IMPLEMENTATION.


 METHOD if_rap_query_provider~select.
   DATA: lt_response    TYPE TABLE OF zfi_cds_tdsreport,
         ls_response    LIKE LINE OF lt_response,
         lt_responseout LIKE lt_response,
         ls_responseout LIKE LINE OF lt_responseout.

   DATA(lv_top)           = io_request->get_paging( )->get_page_size( ).
   DATA(lv_skip)          = io_request->get_paging( )->get_offset( ).
   DATA(lv_max_rows) = COND #( WHEN lv_top = if_rap_query_paging=>page_size_unlimited THEN 0
                               ELSE lv_top ).

   TRY.
       DATA(lt_clause)        = io_request->get_filter( )->get_as_ranges( ).
     CATCH cx_rap_query_filter_no_range INTO DATA(lo_error).
       DATA(lv_msg) = lo_error->get_text( ).
   ENDTRY.

   DATA(lt_parameter)     = io_request->get_parameters( ).
   DATA(lt_fields)        = io_request->get_requested_elements( ).
   DATA(lt_sort)          = io_request->get_sort_elements( ).

   TRY.
       DATA(lt_filter_cond) = io_request->get_filter( )->get_as_ranges( ).
     CATCH cx_rap_query_filter_no_range INTO DATA(lx_no_sel_option).
       lv_msg = lo_error->get_text( ).
   ENDTRY.

   TYPES: BEGIN OF ty_doc_key,
            AccountingDocument TYPE I_OperationalAcctgDocItem-AccountingDocument,
            FiscalYear         TYPE gjahr,
            CompanyCode        TYPE bukrs,
            glaccount          TYPE I_OperationalAcctgDocItem-GLAccount,
          END OF ty_doc_key.

   DATA: lt_doc_key TYPE STANDARD TABLE OF ty_doc_key,
         ls_doc_key TYPE ty_doc_key.

   LOOP AT lt_parameter ASSIGNING FIELD-SYMBOL(<fs_p>).
     CASE <fs_p>-parameter_name.
       WHEN 'P_FROMDATE'.   DATA(p_fromdate) = <fs_p>-value.
       WHEN 'P_TODATE'.   DATA(p_todate) = <fs_p>-value.
     ENDCASE.
   ENDLOOP.

   DATA lv_enddayofmonth TYPE c LENGTH 2.

   DATA: lv_date     TYPE datn,
         lv_year     TYPE i,
         lv_leapyear TYPE c LENGTH 1.

   lv_year =  p_todate+0(4).
   lv_date = |{ lv_year }0301|.
   lv_date = lv_date - 1.

   DATA(lv_month) = p_todate+4(2).

   IF lv_month = '01' OR lv_month = '03' OR lv_month = '05'
   OR lv_month = '07' OR lv_month = '08' OR lv_month = '10'
   OR lv_month = '12'.
     lv_enddayofmonth = '31'.
   ELSEIF lv_month = '02'.
     IF lv_date+6(2) = '29'.
       lv_enddayofmonth = '29'.
     ELSE.
       lv_enddayofmonth = '28'.
     ENDIF.
   ELSE.
     lv_enddayofmonth = '30'.
   ENDIF.

   IF p_fromdate+6(2) = '01' AND p_fromdate+4(2) = p_todate+4(2) AND p_fromdate+0(4) = p_todate+0(4) AND p_todate+6(2) = lv_enddayofmonth.

     LOOP AT lt_filter_cond INTO DATA(ls_filter_cond).

       IF ls_filter_cond-name = 'VOUCHER_NO'.
         DATA(lt_voucher_number) = ls_filter_cond-range[].

       ELSEIF ls_filter_cond-name = 'VOUCHER_TYPE'.
         DATA(lt_documentType) = ls_filter_cond-range[].

       ELSEIF ls_filter_cond-name = 'GLACCOUNT'.
         DATA(lt_GLaccount) = ls_filter_cond-range[].

       ELSEIF ls_filter_cond-name = 'ACCOUNT_CODE'.
         DATA(lt_CustomerSupplierAccount) = ls_filter_cond-range[].

       ELSEIF ls_filter_cond-name = 'COMPANY_CODE'.
         DATA(lt_company_code) = ls_filter_cond-range[].

       ELSEIF ls_filter_cond-name = 'LOCATION'.
         DATA(lt_plant_name1) = ls_filter_cond-range[].

       ELSEIF ls_filter_cond-name = 'PLANTCODE'.
         DATA(lt_planTCODE) = ls_filter_cond-range[].

       ELSEIF ls_filter_cond-name = 'SUPPLIER_ACCOUNT_NAME'.
         DATA(lt_SupplierName) = ls_filter_cond-range[].

       ELSEIF ls_filter_cond-name = 'PAN_NO'.
         DATA(lt_BPTaxNumber) = ls_filter_cond-range[].

       ELSEIF ls_filter_cond-name = 'TDS_DEDUCTION_RATE'.
         DATA(lt_WithholdingTaxPercent) = ls_filter_cond-range[].

       ELSEIF ls_filter_cond-name = 'TDS_BASE_AMOUNT'.
         DATA(lt_WhldgTaxBaseAmtInCoCodeCrcY) = ls_filter_cond-range[].

       ELSEIF ls_filter_cond-name = 'TDS_CODE'.
         DATA(lt_TDS_Code) = ls_filter_cond-range[].

       ENDIF.
     ENDLOOP.

     IF lt_CustomerSupplierAccount IS NOT INITIAL.
       LOOP AT lt_CustomerSupplierAccount ASSIGNING FIELD-SYMBOL(<fs_account_code>).
         IF strlen( <fs_account_code>-low ) < 10.
           <fs_account_code>-low = |{ <fs_account_code>-low ALPHA = IN WIDTH = 10 }|.
         ENDIF.
       ENDLOOP.
     ENDIF.

     SELECT FROM I_OperationalAcctgDocItem AS a
     LEFT JOIN I_Withholdingtaxitem AS f ON a~AccountingDocument = f~AccountingDocument AND a~GLAccount = f~GLAccount AND a~CompanyCode = f~CompanyCode AND a~FiscalYear = f~FiscalYear
     LEFT JOIN i_journalentry AS b ON a~AccountingDocument = b~AccountingDocument AND a~CompanyCode = b~CompanyCode AND a~FiscalYear = b~FiscalYear
     LEFT JOIN zwht_taxcode AS e ON a~GLAccount = e~glaccount AND a~WithholdingTaxCode = e~withholdingtaxcode
     LEFT JOIN ztable_plant AS c ON a~BusinessPlace = c~plant_code
     LEFT JOIN I_GLAccountTextRawData AS d ON a~GLAccount = d~GLAccount AND d~Language = @sy-langu
     FIELDS
     a~AccountingDocument,
     a~AccountingDocumentType,
     a~GLAccount,
     a~CompanyCode,
     a~FiscalYear,
     a~PostingDate,
     a~BusinessPlace,
     F~WithholdingTaxCode,
     a~AmountInCompanyCodeCurrency,
     a~DebitCreditCode,
     c~plant_name1,
     d~GLAccountLongName,
     e~officialwhldgtaxcode,
     e~withholdingtaxpercent
       WHERE
         b~IsReversed IS INITIAL
         AND b~IsReversal IS INITIAL
         AND a~GLAccount BETWEEN '0021603000' AND '0021603021'
         AND a~AmountInFunctionalCurrency  <>  0
         AND b~PostingDate BETWEEN @p_fromdate AND @p_todate
         AND  a~accountingdocument IN @lt_voucher_number
         AND b~CompanyCode IN @lt_company_code
         AND a~BusinessPlace   IN @lt_planTCODE
         AND e~officialwhldgtaxcode IN @lt_TDS_Code
         AND a~AccountingDocumentType IN @lt_documentType
         INTO TABLE @DATA(it_header).

     LOOP AT it_header INTO DATA(wa_header).
       CLEAR ls_doc_key.
       ls_doc_key-AccountingDocument = wa_header-AccountingDocument.
       ls_doc_key-FiscalYear         = wa_header-FiscalYear.
       ls_doc_key-CompanyCode        = wa_header-CompanyCode.
       ls_doc_key-glaccount          = wa_header-GLAccount.
       APPEND ls_doc_key TO lt_doc_key.
     ENDLOOP.

     SORT lt_doc_key BY AccountingDocument FiscalYear CompanyCode.
     DELETE ADJACENT DUPLICATES FROM lt_doc_key COMPARING ALL FIELDS.

     IF lt_doc_key IS NOT INITIAL.

       SELECT FROM i_operationalacctgdocitem AS a
       LEFT JOIN I_Withholdingtaxitem AS f ON a~AccountingDocument = f~AccountingDocument AND a~CompanyCode = f~CompanyCode AND a~FiscalYear = f~FiscalYear
       LEFT JOIN I_BusinessPartner AS b ON a~Supplier = b~BusinessPartner
       LEFT JOIN I_Supplier AS c ON a~Supplier = c~Supplier
         FIELDS a~Supplier,
                a~AccountingDocument,
                b~BusinessPartnerFullName,
                a~FiscalYear,
                a~CompanyCode,
                c~BusinessPartnerPanNumber
         FOR ALL ENTRIES IN @lt_doc_key
         WHERE f~AccountingDocument = @lt_doc_key-AccountingDocument
           AND f~FiscalYear         = @lt_doc_key-FiscalYear
           AND f~CompanyCode        = @lt_doc_key-CompanyCode
          AND a~supplier IS NOT INITIAL
          AND a~Supplier IN @lt_CustomerSupplierAccount
          AND a~accountingdocument IN @lt_voucher_number
          AND a~CompanyCode IN @lt_company_code
          AND b~BusinessPartnerFullName IN @lt_SupplierName
          AND c~BusinessPartnerPanNumber IN @lt_BPTaxNumber
          AND a~AccountingDocumentType IN @lt_documentType
         INTO TABLE @DATA(it_headerSupplier).

       SELECT FROM i_operationalacctgdocitem AS a
       LEFT JOIN I_Withholdingtaxitem AS f ON a~AccountingDocument = f~AccountingDocument AND a~CompanyCode = f~CompanyCode AND a~FiscalYear = f~FiscalYear "AND a~GLAccount = f~GLAccount
       LEFT JOIN I_BusinessPartner AS b ON a~Supplier = b~BusinessPartner
       LEFT JOIN I_Supplier AS c ON a~Supplier = c~Supplier
         FIELDS a~Supplier,
                F~AccountingDocument,
                F~FiscalYear,
                F~GLAccount,
                a~CompanyCode,
                f~WhldgTaxBaseAmtInCoCodeCrcy,
                F~WithholdingTaxCode,
                b~BusinessPartnerFullName,
                c~BusinessPartnerPanNumber
         FOR ALL ENTRIES IN @lt_doc_key
         WHERE f~AccountingDocument = @lt_doc_key-AccountingDocument
           AND f~FiscalYear         = @lt_doc_key-FiscalYear
           AND f~CompanyCode        = @lt_doc_key-CompanyCode
           AND f~GLAccount          = @lt_doc_key-glaccount
          AND a~supplier IS NOT INITIAL
          AND a~Supplier IN @lt_CustomerSupplierAccount
          AND a~accountingdocument IN @lt_voucher_number
          AND a~CompanyCode IN @lt_company_code
          AND b~BusinessPartnerFullName IN @lt_SupplierName
          AND c~BusinessPartnerPanNumber IN @lt_BPTaxNumber
          AND a~AccountingDocumentType IN @lt_documentType
         INTO TABLE @DATA(it_header2).

     ENDIF.

     DELETE it_header WHERE AccountingDocumentType = 'KZ' AND WithholdingTaxCode IS INITIAL .

      LOOP AT it_header INTO DATA(lv_header).
       ls_response-Voucher_date       = lv_header-PostingDate.
       ls_response-voucher_no         = lv_header-AccountingDocument.
       ls_response-voucher_type       = lv_header-AccountingDocumentType.
       ls_response-glaccount          = lv_header-GLAccount.
       ls_response-GLACCOUNTName      = lv_header-GLAccountLongName.
       ls_response-company_code       = lv_header-CompanyCode.
       ls_response-plantcode          = lv_header-BusinessPlace.
       ls_response-DebitCreditCode    = lv_header-DebitCreditCode.
       ls_response-location           = lv_header-plant_name1.
       ls_response-TDS_Amount         = lv_header-AmountInCompanyCodeCurrency * -1.
       ls_response-TAXCode            = lv_header-WithholdingTaxCode .
       ls_response-TDS_Code =  COND string(
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'IM' THEN '194H'
       WHEN lv_header-GLAccount = '0021603001' AND lv_header-WithholdingTaxCode = 'IN' THEN '194H'
       WHEN lv_header-GLAccount = '0021603001' AND lv_header-WithholdingTaxCode = 'H1' THEN '194H'
       WHEN lv_header-GLAccount = '0021603009' AND lv_header-WithholdingTaxCode = 'I8' THEN '194I'
       WHEN lv_header-GLAccount = '0021603009' AND lv_header-WithholdingTaxCode = 'I9' THEN '194I'
       WHEN lv_header-GLAccount = '0021603009' AND lv_header-WithholdingTaxCode = 'I3' THEN '194I'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'A5' THEN '194'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'AI' THEN '194A'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'A3' THEN '194A'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'C0' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'C1' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'IE' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'IF' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'Z1' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'C5' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'C6' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'IG' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'IH' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'Z2' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'C4' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'C7' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'C2' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'C3' THEN '194C'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'D0' THEN '194D'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'II' THEN '194D'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'D1' THEN '194D'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'D5' THEN '194D'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'IJ' THEN '194D'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'D2' THEN '194D'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'I0' THEN '194I'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'I2' THEN '194I'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'IO' THEN '194I'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'IP' THEN '194I'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'I1' THEN '194A'
       WHEN lv_header-GLAccount = '0022090022' AND lv_header-WithholdingTaxCode = 'I5' THEN '194I'
       WHEN lv_header-GLAccount = '0022090022' AND lv_header-WithholdingTaxCode = 'I7' THEN '194I'
       WHEN lv_header-GLAccount = '0022090022' AND lv_header-WithholdingTaxCode = 'IQ' THEN '194I'
       WHEN lv_header-GLAccount = '0022090022' AND lv_header-WithholdingTaxCode = 'IR' THEN '194I'
       WHEN lv_header-GLAccount = '0022090024' AND lv_header-WithholdingTaxCode = 'I6' THEN '19IA'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'IS' THEN '194J'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'IT' THEN '194J'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'J0' THEN '194J'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'J2' THEN '194J'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'J3' THEN '194J'
       WHEN lv_header-GLAccount = '0021603006' AND lv_header-WithholdingTaxCode = 'J4' THEN '194J'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'IU' THEN '194J'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'IV' THEN '194J'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'J2' THEN '194J'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'J5' THEN '194J'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'J6' THEN '194J'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'J7' THEN '194J'
       WHEN lv_header-GLAccount = '0021603006' AND lv_header-WithholdingTaxCode = 'J8' THEN '194J'
       WHEN lv_header-GLAccount = '0021603007' AND lv_header-WithholdingTaxCode = 'J9' THEN '194J'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'K3' THEN '194K'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'K4' THEN '194K'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'L0' THEN '194L'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'L1' THEN '194L'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'L5' THEN '194L'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'L6' THEN '194L'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'M0' THEN '195'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'MQ' THEN '195'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'MR' THEN '195'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'MS' THEN '195'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'MT' THEN '195'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'MU' THEN '195'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'MV' THEN '195'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'MW' THEN '195'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'MX' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = '01' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = '02' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = '03' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = '04' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = '05' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = '06' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'M1' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MY' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MZ' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'M2' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'M5' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MA' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MB' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MC' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MD' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'ME' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MF' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MG' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MH' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'M6' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MI' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MJ' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MK' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'ML' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MM' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MN' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MO' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'MP' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'M7' THEN '195'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'N1' THEN '196B'
       WHEN lv_header-GLAccount = '0021613000' AND lv_header-WithholdingTaxCode = 'N2' THEN '196B'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'N3' THEN '196C'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'N4' THEN '196C'
       WHEN lv_header-GLAccount = '0021537000' AND lv_header-WithholdingTaxCode = 'SB' THEN '195'
       WHEN lv_header-GLAccount = '0021537000' AND lv_header-WithholdingTaxCode = 'ST' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'SC' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'SO' THEN '195'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'I2' THEN '194I'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'I4' THEN '194I'
       WHEN lv_header-GLAccount = '0021603000' AND lv_header-WithholdingTaxCode = 'C0' THEN '194C'
       WHEN lv_header-GLAccount = '0021603002' AND lv_header-WithholdingTaxCode = 'C2' THEN '194C'
       WHEN lv_header-GLAccount = '0021603009' AND lv_header-WithholdingTaxCode = 'I4' THEN '194I'
       WHEN lv_header-GLAccount = '0021603019' AND lv_header-WithholdingTaxCode = 'J2' THEN '194J'


       ELSE lv_header-officialwhldgtaxcode ).

      READ TABLE it_headersupplier INTO DATA(wa_headersupplier) WITH KEY AccountingDocument = lv_header-AccountingDocument CompanyCode = lv_header-CompanyCode FiscalYear = lv_header-FiscalYear.
       ls_response-account_code          = wa_headersupplier-Supplier.
       ls_response-Supplier_Account_Name = wa_headersupplier-BusinessPartnerFullName.
       ls_response-Pan_No                = wa_headersupplier-BusinessPartnerPanNumber.



       READ TABLE it_header2 INTO DATA(wa_header2) WITH KEY AccountingDocument = lv_header-AccountingDocument CompanyCode = lv_header-CompanyCode FiscalYear = lv_header-FiscalYear GLAccount = lv_header-GLAccount.
       IF ls_response-voucher_type = 'KZ'.
         ls_response-TDS_Base_Amount = wa_header2-WhldgTaxBaseAmtInCoCodeCrcy.
       ELSE.
         ls_response-TDS_Base_Amount = wa_header2-WhldgTaxBaseAmtInCoCodeCrcy * -1 .
       ENDIF.

       IF ls_response-TDS_Base_Amount = 0.
         ls_response-TDS_Deduction_Rate = 0.
       ELSE.
         ls_response-TDS_Deduction_Rate = ( ls_response-TDS_Amount / ls_response-TDS_Base_Amount ) * 100 .
       ENDIF.

       APPEND ls_response TO lt_response.
       CLEAR : ls_response , lV_header, wa_header2.
     ENDLOOP.

     sort lt_response by Voucher_date voucher_no voucher_type glaccount GLACCOUNTName company_code plantcode DebitCreditCode location TDS_Amount TAXCode  account_code Supplier_Account_Name Pan_No TDS_Base_Amount TDS_Deduction_Rate.
     delete ADJACENT DUPLICATES FROM lt_response COMPARING ALL FIELDS.
     DATA tds_amount_total TYPE p LENGTH 15 DECIMALS 2.
     DATA tds_baseamount_total TYPE p LENGTH 15 DECIMALS 2.

     LOOP AT lt_response INTO ls_response.
       tds_amount_total += ls_response-TDS_Amount.
       tds_baseamount_total += ls_response-TDS_Base_Amount.
     ENDLOOP.

     SORT lt_response BY Voucher_date voucher_no.
     LOOP AT lt_sort INTO DATA(ls_sort).
       CASE ls_sort-element_name.
         WHEN 'VOUCHER_DATE'.
           SORT lt_response BY Voucher_date ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY Voucher_date DESCENDING.
           ENDIF.

         WHEN 'VOUCHER_NO'.
           SORT lt_response BY voucher_no ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY voucher_no DESCENDING.
           ENDIF.

         WHEN 'GLACCOUNT'.
           SORT lt_response BY glaccount ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY glaccount DESCENDING.
           ENDIF.


         WHEN 'COMPANY_CODE'.
           SORT lt_response BY Company_code ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY Company_code DESCENDING.
           ENDIF.

         WHEN 'ACCOUNT_CODE'.
           SORT lt_response BY account_code ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY account_code DESCENDING.
           ENDIF.

         WHEN 'TDS_CODE'.
           SORT lt_response BY TDS_Code ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY TDS_Code DESCENDING.
           ENDIF.

         WHEN 'TDS_AMOUNT'.
           SORT lt_response BY TDS_Amount ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY TDS_Amount DESCENDING.
           ENDIF.

         WHEN 'PLANTCODE'.
           SORT lt_response BY plantcode ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY plantcode DESCENDING.
           ENDIF.

         WHEN 'LOCATION'.
           SORT lt_response BY location ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY location DESCENDING.
           ENDIF.

         WHEN 'TDS_DEDUCTION_RATE'.
           SORT lt_response BY TDS_Deduction_Rate ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY TDS_Deduction_Rate DESCENDING.
           ENDIF.


         WHEN 'SUPPLIER_ACCOUNT_NAME'.
           SORT lt_response BY Supplier_Account_Name ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY Supplier_Account_Name DESCENDING.
           ENDIF.

         WHEN 'PAN_NO'.
           SORT lt_response BY Pan_No ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY Pan_No DESCENDING.
           ENDIF.


         WHEN 'TDS_BASE_AMOUNT'.
           SORT lt_response BY TDS_Base_Amount ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY TDS_Base_Amount DESCENDING.
           ENDIF.


         WHEN 'LOWER_DEDUCTION_NO'.
           SORT lt_response BY Lower_Deduction_No ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY Lower_Deduction_No DESCENDING.
           ENDIF.

         WHEN 'ACCOUNTINGDOCUMENTTYPE'.
           SORT lt_response BY Accountingdocumenttype ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY Accountingdocumenttype DESCENDING.
           ENDIF.


         WHEN 'DEBITCREDITCODE'.
           SORT lt_response BY DebitCreditCode ASCENDING.
           IF ls_sort-descending = abap_true.
             SORT lt_response BY DebitCreditCode DESCENDING.
           ENDIF.

       ENDCASE.
     ENDLOOP.

     CLEAR ls_response.
     ls_response-voucher_no = 'TOTAL'.
     ls_response-tds_amount = tds_amount_total.
     ls_response-TDS_Deduction_Rate = ' '.
     ls_response-tds_base_amount = tds_baseamount_total.
     ls_response-Voucher_date = '00000000'.
     APPEND ls_response TO lt_response.

     lv_max_rows = lv_skip + lv_top.
     IF lv_skip > 0.
       lv_skip = lv_skip + 1.
     ENDIF.


     CLEAR lt_responseout.
     LOOP AT lt_response ASSIGNING FIELD-SYMBOL(<lfs_out_line_item>) FROM lv_skip TO lv_max_rows.
       ls_responseout = <lfs_out_line_item>.
       APPEND ls_responseout TO lt_responseout.
     ENDLOOP.

     io_response->set_total_number_of_records( lines( lt_response ) ).
     io_response->set_data( lt_responseout ).

   ENDIF.
 ENDMETHOD.
ENDCLASS.
