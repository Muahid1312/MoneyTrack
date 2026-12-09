import '../../../data/repositories/managed_fund_repository.dart';
import '../domain/managed_fund.dart';

/// Inclusive local calendar dates. Replay in posting order, then attribute
/// each movement's financial delta to its recorded transaction date.
class FundPeriod {
  FundPeriod(ManagedFundDetail detail, {DateTime? start, DateTime? end}) {
    final from = start == null ? null : DateTime(start.year,start.month,start.day);
    final until = end == null ? null : DateTime(end.year,end.month,end.day+1);
    if (from != null && until != null && !from.isBefore(until)) {
      throw ArgumentError('Invalid report date range');
    }
    final running = ManagedLedger(detail.ledger.fund);
    for (final event in detail.ledger.events) {
      final beforeCash = running.cash;
      final beforeReceived = running.received;
      final beforeExpense = running.expenses;
      final beforeOutstanding = running.outstanding;
      running.apply(event);
      final cashDelta = running.cash-beforeCash;
      final receivedDelta = running.received-beforeReceived;
      final expenseDelta = running.expenses-beforeExpense;
      final outstandingDelta = running.outstanding-beforeOutstanding;
      final date = event.date.toLocal();
      if (from != null && date.isBefore(from)) {
        openingCash += cashDelta;
        openingOutstanding += outstandingDelta;
      } else if (until == null || date.isBefore(until)) {
        events.add(event);
        received += receivedDelta;
        expenses += expenseDelta;
        cashMovement += cashDelta;
        outstandingMovement += outstandingDelta;
        expenseDeltas[event.id] = expenseDelta;
      }
    }
  }
  final events = <FundEvent>[];
  final expenseDeltas = <int,int>{};
  int openingCash=0, openingOutstanding=0, received=0, expenses=0;
  int cashMovement=0, outstandingMovement=0;
  int get closingCash => openingCash+cashMovement;
  int get closingOutstanding => openingOutstanding+outstandingMovement;
  int get returnable => closingCash >= closingOutstanding ? closingCash-closingOutstanding : 0;
  int get shortfall => closingCash >= closingOutstanding ? 0 : closingOutstanding-closingCash;
}
